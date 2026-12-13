-- LOCAL DESIGN ONLY. No deployment, scheduler, birthday posts or notifications.
-- Requires community_wall_interactions.sql and canonical profile/account helpers.
begin;
create table community_private.celebration_preferences (
 member_id uuid primary key references public.profiles(id),
 birthday_enabled boolean not null default false,
 consent_birth_date date,
 version integer not null check(version>0),
 updated_at timestamptz not null default clock_timestamp(),
 check(not birthday_enabled or consent_birth_date is not null)
);
create table community_private.celebration_preference_audit (
 id uuid primary key default gen_random_uuid(),
 member_id uuid not null references public.profiles(id),
 actor_id uuid not null references public.profiles(id),
 birthday_enabled boolean not null,
 version integer not null check(version>0),
 recorded_at timestamptz not null default clock_timestamp(),
 unique(member_id,version),check(actor_id=member_id)
);
alter table community_private.celebration_preferences enable row level security;
alter table community_private.celebration_preferences force row level security;
alter table community_private.celebration_preference_audit enable row level security;
alter table community_private.celebration_preference_audit force row level security;
revoke all on community_private.celebration_preferences,community_private.celebration_preference_audit from public,anon,authenticated,service_role;
create trigger community_preference_audit_immutable before update or delete on community_private.celebration_preference_audit
for each row execute function community_private.immutable_audit();

-- Private input for a future processor. Do not use caller-bound eligibility helpers
-- to evaluate other members. No public guardian-consent override exists.
create function community_private.can_enable_birthday(member_record uuid) returns boolean
language sql stable security definer set search_path=pg_catalog as $$
 select exists(select from public.profiles p where p.id=member_record
  and p.account_status='active' and p.date_of_passing is null
  and p.date_of_birth is not null and isfinite(p.date_of_birth)
  and p.date_of_birth>date '0001-01-01'
  and p.date_of_birth+interval '18 years'<=(current_timestamp at time zone 'Asia/Jakarta')::date
  and exists(select from public.class_memberships m join public.classes c on c.id=m.class_id
    where m.user_id=p.id and m.status='active' and c.is_active));
$$;
create function community_private.birthday_consented(member_record uuid) returns boolean
language sql stable security definer set search_path=pg_catalog as $$
 select community_private.can_enable_birthday(member_record) and exists(
  select from community_private.celebration_preferences pref join public.profiles p on p.id=pref.member_id
  where pref.member_id=member_record and pref.birthday_enabled and pref.consent_birth_date=p.date_of_birth);
$$;

-- No target-member argument, including for Super Admin. Personal consent is own-only.
create function public.get_my_wall_preferences() returns jsonb
language plpgsql stable security definer set search_path=pg_catalog as $$
declare actor uuid:=auth.uid();result jsonb;
begin
 if not coalesce(public.is_active_app_user(actor),false) then
  raise exception using errcode='42501',message='Account unavailable';end if;
 select jsonb_build_object('birthday_enabled',coalesce(pref.birthday_enabled,false),'effective_birthday',community_private.birthday_consented(actor),
  'can_enable_birthday',community_private.can_enable_birthday(actor),'version',coalesce(pref.version,0)) into result
 from public.profiles p left join community_private.celebration_preferences pref on pref.member_id=p.id where p.id=actor;
 if result is null then raise exception using errcode='42501',message='Account unavailable';end if;
 return result;
end$$;
create function public.save_my_wall_preferences(enable_birthday boolean,expected_version integer) returns jsonb
language plpgsql security definer set search_path=pg_catalog as $$
declare actor uuid:=auth.uid();birth_date date;previous community_private.celebration_preferences%rowtype;
begin
 -- Serializes first saves and blocks concurrent DOB/account changes.
 select p.date_of_birth into birth_date from public.profiles p where p.id=actor for update;
 if not found or not coalesce(public.is_active_app_user(actor),false) then
  raise exception using errcode='42501',message='Account unavailable';end if;
 if enable_birthday is null or expected_version is null or expected_version<0 then
  raise exception using errcode='22023',message='Invalid celebration preference';end if;
 -- Stabilize membership/class eligibility while saving. Opt-out is always permitted.
 perform 1 from public.class_memberships m join public.classes c on c.id=m.class_id where m.user_id=actor for share of m,c;
 select * into previous from community_private.celebration_preferences where member_id=actor for update;
 if coalesce(previous.version,0)<>expected_version then
  raise exception using errcode='40001',message='Preferences changed; reload first';end if;
 if enable_birthday and not community_private.can_enable_birthday(actor) then
  raise exception using errcode='42501',message='Birthday celebration consent is not available for this account';end if;
 -- A repeated confirmed value is a no-op, not a new consent/audit record.
 if previous.member_id is not null and previous.birthday_enabled=enable_birthday
  and (not enable_birthday or previous.consent_birth_date=birth_date) then
  return public.get_my_wall_preferences();end if;
 insert into community_private.celebration_preferences(member_id,birthday_enabled,consent_birth_date,version)
 values(actor,enable_birthday,case when enable_birthday then birth_date end,expected_version+1)
 on conflict(member_id) do update set birthday_enabled=excluded.birthday_enabled,consent_birth_date=excluded.consent_birth_date,
  version=excluded.version,updated_at=clock_timestamp();
 insert into community_private.celebration_preference_audit(member_id,actor_id,birthday_enabled,version)
 values(actor,actor,enable_birthday,expected_version+1);
 return public.get_my_wall_preferences();
end$$;
revoke all on function community_private.can_enable_birthday(uuid),community_private.birthday_consented(uuid),public.get_my_wall_preferences(),public.save_my_wall_preferences(boolean,integer) from public,anon,authenticated,service_role;
grant execute on function public.get_my_wall_preferences(),public.save_my_wall_preferences(boolean,integer) to authenticated;
commit;
