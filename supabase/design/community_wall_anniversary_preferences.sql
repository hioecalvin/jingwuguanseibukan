-- Apply after the wall timeline. The scheduler and activation are separate.
create table community_private.anniversary_choices (
 member_id uuid primary key references public.profiles(id),
 enabled boolean not null,
 join_version integer,
 birth_date date,
 version integer not null check(version>0),
 check(not enabled or (join_version is not null and birth_date is not null))
);
create table community_private.anniversary_choice_log (
 member_id uuid not null references public.profiles(id),
 version integer not null,
 enabled boolean not null,
 recorded_at timestamptz not null default clock_timestamp(),
 primary key(member_id,version)
);
alter table community_private.anniversary_choices enable row level security;
alter table community_private.anniversary_choices force row level security;
alter table community_private.anniversary_choice_log enable row level security;
alter table community_private.anniversary_choice_log force row level security;
revoke all on community_private.anniversary_choices, community_private.anniversary_choice_log from public,anon,authenticated,service_role;
create trigger immutable_anniversary_choice_log before update or delete on community_private.anniversary_choice_log
for each row execute function community_private.immutable_audit();

create function community_private.anniversary_consent(person uuid) returns boolean
language sql stable security definer set search_path=pg_catalog as $$
 select community_private.can_enable_birthday(person)
 and community_private.verified_original_join_date(person) is not null
 and exists(select from community_private.anniversary_choices a
   join community_private.original_join_sources j on j.member_id=a.member_id and j.version=a.join_version
   join public.profiles p on p.id=a.member_id and p.date_of_birth=a.birth_date
   where a.member_id=person and a.enabled);
$$;
create function public.get_my_anniversary_preference() returns jsonb
language plpgsql stable security definer set search_path=pg_catalog as $$
declare actor uuid:=auth.uid();
begin
 if not coalesce(public.is_active_app_user(actor),false) then raise insufficient_privilege;end if;
 return (select jsonb_build_object('eligible', community_private.can_enable_birthday(actor)
   and community_private.verified_original_join_date(actor) is not null,
   'enabled',coalesce(a.enabled,false),'effective',community_private.anniversary_consent(actor),'version',coalesce(a.version,0))
   from public.profiles p left join community_private.anniversary_choices a on a.member_id=p.id where p.id=actor);
end$$;

create function public.save_my_anniversary_preference(enable_anniversary boolean,expected_version integer) returns jsonb
language plpgsql security definer set search_path=pg_catalog as $$
declare actor uuid:=auth.uid(); dob date; joined integer; previous community_private.anniversary_choices%rowtype;
begin
 select date_of_birth into dob from public.profiles where id=actor for update;
 if not found or not coalesce(public.is_active_app_user(actor),false) then raise insufficient_privilege;end if;
 if enable_anniversary is null or expected_version is null or expected_version<0 then raise invalid_parameter_value;end if;
 select version into joined from community_private.original_join_sources where member_id=actor for share;
 select * into previous from community_private.anniversary_choices where member_id=actor for update;
 if coalesce(previous.version,0)<>expected_version then raise serialization_failure;end if;
 if enable_anniversary and (not community_private.can_enable_birthday(actor)
   or joined is null or community_private.verified_original_join_date(actor) is null) then raise insufficient_privilege;end if;
 if previous.enabled=enable_anniversary and (not enable_anniversary or (joined=previous.join_version and previous.birth_date=dob)) then
   return public.get_my_anniversary_preference();end if;
 insert into community_private.anniversary_choices(member_id,enabled,join_version,birth_date,version)
 values(actor,enable_anniversary,case when enable_anniversary then joined end,case when enable_anniversary then dob end,expected_version+1)
 on conflict(member_id) do update set enabled=excluded.enabled,join_version=excluded.join_version,birth_date=excluded.birth_date,version=excluded.version;
 insert into community_private.anniversary_choice_log(member_id,version,enabled) values(actor,expected_version+1,enable_anniversary);
 return public.get_my_anniversary_preference();
end$$;
revoke all on function public.get_my_anniversary_preference(),public.save_my_anniversary_preference(boolean,integer),community_private.anniversary_consent(uuid) from public,anon,authenticated,service_role;
grant execute on function public.get_my_anniversary_preference(),public.save_my_anniversary_preference(boolean,integer) to authenticated;

-- Enforce consent even when an internal caller bypasses the daily selection.
create function community_private.check_anniversary_choice() returns trigger
language plpgsql security definer set search_path=pg_catalog as $$
begin
 if new.kind='membership_anniversary' and community_private.anniversary_consent(new.member_id) is not true then
   raise insufficient_privilege;end if;
 return new;
end$$;
revoke all on function community_private.check_anniversary_choice() from public,anon,authenticated,service_role;
create trigger require_anniversary_choice before insert on community_private.celebration_occurrences
for each row execute function community_private.check_anniversary_choice();

create function community_private.run_wall_celebrations() returns void
language plpgsql security invoker set search_path=pg_catalog as $$
declare local_day date:=(clock_timestamp() at time zone 'Asia/Jakarta')::date; candidate record; dojo uuid;
begin
 if not pg_try_advisory_xact_lock(hashtextextended('myjs:wall-celebrations',0)) then return;end if;
 if not exists(select from community_private.celebration_settings where singleton and enabled and system_author is not null) then return;end if;
 for candidate in
   select p.id, occasion.kind from public.profiles p
   cross join lateral (
     select 'birthday'::text as kind where community_private.birthday_consented(p.id)
       and public.memorial_anniversary_matches(p.date_of_birth,local_day)
     union all
     select 'membership_anniversary' from community_private.original_join_sources j
       where j.member_id=p.id and extract(year from j.original_joined_date)<extract(year from local_day)
        and public.memorial_anniversary_matches(j.original_joined_date,local_day)
        and community_private.anniversary_consent(p.id)
   ) occasion
   where exists(select from public.class_memberships m join public.classes cl on cl.id=m.class_id and cl.is_active
     join public.dojos d on d.id=m.dojo_id and d.class_id=m.class_id and d.active where m.user_id=p.id and m.status='active')
   and not exists(select from community_private.celebration_occurrences o where o.member_id=p.id and o.kind=occasion.kind and o.event_year=extract(year from local_day))
   order by p.id,occasion.kind
 loop
   if (clock_timestamp() at time zone 'Asia/Jakarta')::date<>local_day then return;end if;
   begin
     perform community_private.publish_due_member_celebration(candidate.id,candidate.kind);
   exception when insufficient_privilege or invalid_parameter_value then continue;
   end;
 end loop;
 for dojo in
   select s.source_id from community_private.dojo_establishment_sources s
   where extract(year from s.established_date)<extract(year from local_day)
     and public.memorial_anniversary_matches(s.established_date,local_day)
     and community_private.verified_dojo_establishment_date(s.source_id) is not null
     and not exists(select from community_private.dojo_celebration_occurrences o where o.source_id=s.source_id and o.event_year=extract(year from local_day))
   order by s.source_id
 loop
   if (clock_timestamp() at time zone 'Asia/Jakarta')::date<>local_day then return;end if;
   begin
     perform community_private.publish_due_dojo_celebration(dojo);
   exception when insufficient_privilege or invalid_parameter_value then continue;
   end;
 end loop;
end$$;
revoke all on function community_private.run_wall_celebrations() from public,anon,authenticated,service_role;
