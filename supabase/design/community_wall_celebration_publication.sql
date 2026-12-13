-- LOCAL DESIGN ONLY. No hosted changes, public API or scheduler activation.
-- Requires wall publication, preferences, anniversary sources and assessment guards.
begin;
create table community_private.celebration_settings (
 singleton boolean primary key default true check(singleton),
 enabled boolean not null default false,
 system_author uuid references public.profiles(id),
 check(not enabled or system_author is not null)
);
insert into community_private.celebration_settings(singleton) values(true);
create table community_private.celebration_occurrences (
 member_id uuid not null references public.profiles(id),
 kind text not null check(kind in('birthday','membership_anniversary')),
 event_year integer not null check(event_year between 1 and 9999),
 event_date date not null,
 post_id uuid not null unique references community_private.posts(announcement_id),
 source_date date not null check(isfinite(source_date)),
 source_version integer not null,
 name_snapshot text not null,
 recorded_at timestamptz not null default clock_timestamp(),
 primary key(member_id,kind,event_year),check(extract(year from event_date)=event_year)
);
alter table community_private.celebration_settings enable row level security;
alter table community_private.celebration_settings force row level security;
alter table community_private.celebration_occurrences enable row level security;
alter table community_private.celebration_occurrences force row level security;
revoke all on community_private.celebration_settings,community_private.celebration_occurrences from public,anon,authenticated,service_role;
create trigger community_celebration_occurrence_immutable before update or delete on community_private.celebration_occurrences
for each row execute function community_private.immutable_audit();

-- Existing published celebrations retain their historical consent; opt-out prevents
-- future posts. Changed authoritative DOB/join evidence or name hides stale content.
create function community_private.celebration_source_current(target_post uuid) returns boolean
language sql stable security definer set search_path=pg_catalog as $$
 select not exists(select from community_private.celebration_occurrences where post_id=target_post)
 or exists(select from community_private.celebration_occurrences o join public.profiles p on p.id=o.member_id
  where o.post_id=target_post and p.full_name=o.name_snapshot and (
   (o.kind='birthday' and p.date_of_birth=o.source_date)
   or (o.kind='membership_anniversary' and community_private.verified_original_join_date(o.member_id)=o.source_date
    and exists(select from community_private.original_join_sources s where s.member_id=o.member_id and s.version=o.source_version))));
$$;
create or replace function community_private.can_read(target_post uuid) returns boolean
language sql stable security definer set search_path=pg_catalog as $$
 select coalesce(public.is_active_app_user(auth.uid()),false) and exists(
  select from community_private.posts p join public.announcements a on a.id=p.announcement_id
  where p.announcement_id=target_post and not p.retracted and a.published
   and community_private.assessment_source_current(target_post)
   and community_private.celebration_source_current(target_post)
   and (public.is_active_super_admin(auth.uid()) or public.can_view_announcement(a.id,a.class_id) or community_private.can_moderate(a.id))
   and (community_private.can_moderate(target_post) or exists(
    select from community_private.scopes s join public.class_memberships m
     on m.class_id=s.class_id and m.dojo_id=s.dojo_id
    where s.post_id=target_post and m.user_id=auth.uid() and m.status::text in('active','break','break_1','break_2'))));
$$;

create function community_private.publish_due_member_celebration(target_member uuid,celebration_kind text) returns jsonb
language plpgsql security definer set search_path=pg_catalog as $$
declare config community_private.celebration_settings%rowtype;person public.profiles%rowtype;
 prior community_private.celebration_occurrences%rowtype;today date;source_date date;source_version integer;
 occurrence_year integer;event_key text;post uuid;scopes jsonb;scope jsonb;title text;message text;years integer;suffix text;
begin
 if target_member is null or celebration_kind is null or celebration_kind not in('birthday','membership_anniversary') then
  raise exception using errcode='22023',message='Valid member and celebration kind required';end if;
 select * into config from community_private.celebration_settings where singleton for share;
 if not found or not config.enabled or config.system_author is null then
  raise exception using errcode='55000',message='Automatic celebrations are disabled';end if;
 -- The immutable evidence set can still grow. Freeze inserts before acquiring
 -- profile locks, matching verify_original_join_source's lock order. Otherwise a
 -- correction could invalidate the snapshot after validation but before commit.
 if celebration_kind='membership_anniversary' then
  lock table member_import_private.membership_joined_date_updates in share mode;
 end if;
 -- Deterministic locks serialize same-member/year retries and stabilize identity,
 -- current consent, active scopes and source evidence during one publication.
 perform p.id from public.profiles p where p.id in(target_member,config.system_author) order by p.id for update;
 select * into person from public.profiles where id=target_member;
 if not found or person.account_status<>'active' or person.date_of_passing is not null
  or nullif(btrim(person.full_name),'') is null then raise exception using errcode='42501',message='Member not eligible';end if;
 if not exists(select from public.profiles p where p.id=config.system_author and p.account_status='active' and p.date_of_passing is null) then
  raise exception using errcode='42501',message='Configured system author unavailable';end if;
 perform m.id from public.class_memberships m join public.classes c on c.id=m.class_id
  join public.dojos d on d.id=m.dojo_id and d.class_id=m.class_id
  where m.user_id=target_member order by m.id for share of m,c,d;
 perform 1 from community_private.celebration_preferences where member_id=target_member for share;
 perform 1 from community_private.original_join_sources where member_id=target_member for share;
 today:=(clock_timestamp() at time zone 'Asia/Jakarta')::date;occurrence_year:=extract(year from today)::integer;
 event_key:=celebration_kind||':'||target_member::text||':'||occurrence_year::text;
 select * into prior from community_private.celebration_occurrences where member_id=target_member and kind=celebration_kind and celebration_occurrences.event_year=occurrence_year;
 if prior.post_id is not null then
  return jsonb_build_object('post_id',prior.post_id,'event_key',event_key,'created',false);end if;
 select jsonb_agg(jsonb_build_object('class_id',s.class_id,'dojo_id',s.dojo_id) order by s.class_id,s.dojo_id) into scopes
 from (select distinct m.class_id,m.dojo_id from public.class_memberships m join public.classes c on c.id=m.class_id
  join public.dojos d on d.id=m.dojo_id and d.class_id=m.class_id
  where m.user_id=target_member and m.status='active' and c.is_active and d.active)s;
 if scopes is null or jsonb_array_length(scopes)>100 then raise exception using errcode='42501',message='Active celebration scopes unavailable';end if;
 if celebration_kind='birthday' then
  if not community_private.birthday_consented(target_member) then raise exception using errcode='42501',message='Current birthday consent required';end if;
  source_date:=person.date_of_birth;
  select version into source_version from community_private.celebration_preferences where member_id=target_member;
  title:='Happy Birthday, '||person.full_name||'!';
  message:=to_char(today,'FMDD FMMonth')||E'\n\nWishing you a wonderful birthday and another year of happiness, growth and martial arts training! From everyone at Jingwuguan Seibukan.';
 else
  source_date:=community_private.verified_original_join_date(target_member);
  if source_date is null or extract(year from source_date)>=occurrence_year then
   raise exception using errcode='22023',message='Verified completed JS anniversary required';end if;
  select version into source_version from community_private.original_join_sources where member_id=target_member;
  years:=occurrence_year-extract(year from source_date)::integer;
  suffix:=case when years%100 between 11 and 13 then 'th' when years%10=1 then 'st' when years%10=2 then 'nd' when years%10=3 then 'rd' else 'th' end;
  title:='Happy '||years::text||suffix||' JS Anniversary, '||person.full_name||'!';
  message:='Congratulations on '||years::text||case when years=1 then ' year' else ' years' end||' with Jingwuguan Seibukan! Thank you for your dedication and contributions to our martial arts community.';
 end if;
 if not public.memorial_anniversary_matches(source_date,today) then
  raise exception using errcode='22023',message='Only celebrations due today may be published';end if;
 -- No past-date parameter. No content/scopes/member facts accepted from a caller.
 insert into public.announcements(title,message,class_id,created_by,published,announcement_type)
 values(title,message,null,config.system_author,false,'general') returning id into post;
 insert into community_private.posts(announcement_id,event_date,historical) values(post,today,false);
 insert into community_private.sources(source_key,post_id,revision) values(event_key,post,1);
 for scope in select value from jsonb_array_elements(scopes) loop
  insert into community_private.scopes(post_id,class_id,dojo_id) values(post,(scope->>'class_id')::uuid,(scope->>'dojo_id')::uuid);
  insert into public.announcement_recipient_classes(announcement_id,class_id) values(post,(scope->>'class_id')::uuid) on conflict do nothing;
 end loop;
 insert into community_private.tags(post_id,member_id) values(post,target_member);
 insert into community_private.celebration_occurrences(member_id,kind,event_year,event_date,post_id,source_date,source_version,name_snapshot)
 values(target_member,celebration_kind,occurrence_year,today,post,source_date,source_version,person.full_name);
 -- Prevent a long-running transaction crossing midnight from publishing yesterday.
 if (clock_timestamp() at time zone 'Asia/Jakarta')::date<>today then
  raise exception using errcode='40001',message='School date changed; retry';end if;
 update public.announcements set published=true where id=post;
 return jsonb_build_object('post_id',post,'event_key',event_key,'created',true);
end$$;
revoke all on function community_private.celebration_source_current(uuid),community_private.can_read(uuid),community_private.publish_due_member_celebration(uuid,text) from public,anon,authenticated,service_role;

-- No automatic delivery until the real outbox/preferences/revalidation path is
-- verified. Ordinary manual posts retain the prior notification implementation.
create or replace function community_private.notify_wall_published(target_post uuid) returns integer
language plpgsql security definer set search_path=pg_catalog as $$
declare item record;recipient uuid;created_count integer:=0;
begin
 if exists(select from community_private.celebration_occurrences where post_id=target_post) then return 0;end if;
 -- Serializes retries from the publication trigger and a service retry.
 perform p.announcement_id from community_private.posts p where p.announcement_id=target_post for update;
 select a.id,a.title,a.message,p.historical,p.retracted,a.published into item
 from public.announcements a join community_private.posts p on p.announcement_id=a.id where a.id=target_post;
 if not found or not item.published or item.historical or item.retracted then return 0;end if;
 for recipient in
  select distinct m.user_id from community_private.scopes s
  join public.class_memberships m on m.class_id=s.class_id and m.dojo_id=s.dojo_id
  join public.profiles p on p.id=m.user_id
  where s.post_id=target_post and m.status::text in('active','break','break_1','break_2')
   and p.auth_user_id is not null and p.account_status='active' and p.date_of_passing is null
   and exists(select from public.announcement_recipient_classes r where r.announcement_id=target_post and r.class_id=m.class_id)
 loop
  if not exists(select from public.notifications n where n.user_id=recipient and n.notification_type='announcement_published'
    and n.reference_type='announcement' and n.reference_id=target_post) then
   perform public.create_notification(recipient,'announcement_published',item.title,item.message,'announcement',item.id,
    jsonb_build_object('announcement_id',item.id,'community_wall',true));
   created_count:=created_count+1;
  end if;
 end loop;
 return created_count;
end$$;
revoke all on function community_private.notify_wall_published(uuid) from public,anon,authenticated,service_role;
commit;
