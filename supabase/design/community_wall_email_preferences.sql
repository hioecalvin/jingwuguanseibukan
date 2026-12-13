-- LOCAL CANDIDATE ONLY. No existing recipient email preference was found in the
-- inspected app/historical catalog. Reconcile current hosted preferences before
-- installation; never duplicate or override a subsequently discovered opt-out.
-- Separate from birthday-publication consent. No enrollment, backfill or sender.
begin;
create table community_private.wall_email_preferences (
 member_id uuid primary key references public.profiles(id),
 enabled boolean not null default false,
 consent_address text,
 version integer not null check(version>0),
 updated_at timestamptz not null default clock_timestamp(),
 check((enabled and consent_address is not null) or (not enabled and consent_address is null))
);
create table community_private.wall_email_preference_audit (
 id bigint generated always as identity primary key,
 member_id uuid not null references public.profiles(id),
 actor_id uuid not null references public.profiles(id),
 enabled boolean not null,
 consent_address text,
 version integer not null check(version>0),
 recorded_at timestamptz not null default clock_timestamp(),
 unique(member_id,version),check(actor_id=member_id),
 check((enabled and consent_address is not null) or (not enabled and consent_address is null))
);
alter table community_private.wall_email_preferences enable row level security;
alter table community_private.wall_email_preferences force row level security;
alter table community_private.wall_email_preference_audit enable row level security;
alter table community_private.wall_email_preference_audit force row level security;
revoke all on community_private.wall_email_preferences,community_private.wall_email_preference_audit from public,anon,authenticated,service_role;
create trigger wall_email_preference_audit_immutable before update or delete on community_private.wall_email_preference_audit
 for each row execute function community_private.immutable_audit();

create function community_private.wall_email_opted_in(recipient uuid) returns boolean
language sql stable security definer set search_path=pg_catalog as $$
 select exists(select from community_private.wall_email_preferences pref where pref.member_id=recipient and pref.enabled
  and pref.consent_address=community_private.wall_verified_email(recipient));
$$;
create function public.get_my_wall_email_preference() returns jsonb
language plpgsql stable security definer set search_path=pg_catalog as $$
declare actor uuid:=auth.uid();result jsonb;begin
 if not coalesce(public.is_active_app_user(actor),false) then raise exception using errcode='42501',message='Account unavailable';end if;
 select jsonb_build_object('enabled',coalesce(pref.enabled,false),'effective',community_private.wall_email_opted_in(actor),
  'can_enable',community_private.wall_verified_email(actor) is not null,'version',coalesce(pref.version,0)) into result
 from public.profiles p left join community_private.wall_email_preferences pref on pref.member_id=p.id where p.id=actor;
 if result is null then raise exception using errcode='42501',message='Account unavailable';end if;
 return result;
end$$;
create function public.save_my_wall_email_preference(enable_email boolean,expected_version integer) returns jsonb
language plpgsql security definer set search_path=pg_catalog as $$
declare actor uuid:=auth.uid();address text;previous community_private.wall_email_preferences%rowtype;begin
 if not coalesce(public.is_active_app_user(actor),false) then raise exception using errcode='42501',message='Account unavailable';end if;
 if enable_email is null or expected_version is null or expected_version<0 or expected_version>=2147483647 then
  raise exception using errcode='22023',message='Invalid email preference';end if;
 -- Auth updates can synchronize the profile. Use Auth-before-profile order to
 -- avoid reversing that order, and recheck all eligibility after waiting.
 perform 1 from auth.users where id=actor for share;
 perform 1 from public.profiles where id=actor for update;
 if not coalesce(public.is_active_app_user(actor),false) then raise exception using errcode='42501',message='Account unavailable';end if;
 select * into previous from community_private.wall_email_preferences where member_id=actor for update;
 if coalesce(previous.version,0)<>expected_version then raise exception using errcode='40001',message='Preferences changed; reload first';end if;
 address:=community_private.wall_verified_email(actor);
 if enable_email and address is null then raise exception using errcode='42501',message='Verify your current email before enabling wall emails';end if;
 if coalesce(previous.enabled,false)=enable_email and (not enable_email or previous.consent_address=address) then
  return public.get_my_wall_email_preference();end if;
 insert into community_private.wall_email_preferences(member_id,enabled,consent_address,version)
 values(actor,enable_email,case when enable_email then address end,expected_version+1)
 on conflict(member_id) do update set enabled=excluded.enabled,consent_address=excluded.consent_address,
  version=excluded.version,updated_at=clock_timestamp();
 insert into community_private.wall_email_preference_audit(member_id,actor_id,enabled,consent_address,version)
 values(actor,actor,enable_email,case when enable_email then address end,expected_version+1);
 return public.get_my_wall_email_preference();
end$$;
revoke all on function community_private.wall_email_opted_in(uuid),public.get_my_wall_email_preference(),
 public.save_my_wall_email_preference(boolean,integer) from public,anon,authenticated,service_role;
grant execute on function public.get_my_wall_email_preference(),public.save_my_wall_email_preference(boolean,integer) to authenticated;
commit;
