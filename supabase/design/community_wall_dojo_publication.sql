-- LOCAL DESIGN ONLY. Requires reviewed dojo sources and celebration publication.
-- No real source/date, browser endpoint, scheduler or delivery is enabled.
begin;
create table community_private.dojo_celebration_occurrences (
 source_id uuid not null references community_private.dojo_establishment_sources(source_id),
 event_year integer not null check(event_year between 1 and 9999),
 event_date date not null check(isfinite(event_date)),
 post_id uuid not null unique references community_private.posts(announcement_id),
 source_date date not null check(isfinite(source_date)),
 source_version integer not null check(source_version>0),
 scope_snapshot jsonb not null,
 recorded_at timestamptz not null default clock_timestamp(),
 primary key(source_id,event_year),check(extract(year from event_date)=event_year)
);
alter table community_private.dojo_celebration_occurrences enable row level security;
alter table community_private.dojo_celebration_occurrences force row level security;
revoke all on community_private.dojo_celebration_occurrences from public,anon,authenticated,service_role;
create trigger community_dojo_celebration_immutable before update or delete on community_private.dojo_celebration_occurrences
for each row execute function community_private.immutable_audit();

-- A published source cannot release its underlying dojo IDs to a new source and
-- thereby produce a second anniversary in the same year. Date/name reviews may
-- still retain audit history, but changes hide the old post pending correction.
create function community_private.freeze_published_dojo_source() returns trigger
language plpgsql security definer set search_path=pg_catalog as $$
begin
 if exists(select from community_private.dojo_celebration_occurrences where source_id=old.source_id) then
  if tg_op='DELETE' then raise exception using errcode='23514',message='Published dojo source identity is permanent';end if;
  if new.source_id is distinct from old.source_id or
   array(select x->>'dojo_id' from jsonb_array_elements(new.scope_snapshot)x order by x->>'dojo_id') is distinct from
   array(select x->>'dojo_id' from jsonb_array_elements(old.scope_snapshot)x order by x->>'dojo_id') then
   raise exception using errcode='23514',message='Published dojo source mappings are permanent';end if;
 end if;
 if tg_op='DELETE' then return old;end if;return new;
end$$;
create trigger community_freeze_published_dojo_source before update or delete on community_private.dojo_establishment_sources
for each row execute function community_private.freeze_published_dojo_source();

create function community_private.dojo_celebration_source_current(target_post uuid) returns boolean
language sql stable security definer set search_path=pg_catalog as $$
 select not exists(select from community_private.dojo_celebration_occurrences where post_id=target_post)
 or exists(select from community_private.dojo_celebration_occurrences o
  join community_private.dojo_establishment_sources s on s.source_id=o.source_id
  where o.post_id=target_post and s.version=o.source_version and s.scope_snapshot=o.scope_snapshot
   and community_private.verified_dojo_establishment_date(o.source_id)=o.source_date);
$$;

create function community_private.publish_due_dojo_celebration(target_source uuid) returns jsonb
language plpgsql security definer set search_path=pg_catalog as $$
declare config community_private.celebration_settings%rowtype;source community_private.dojo_establishment_sources%rowtype;
 prior community_private.dojo_celebration_occurrences%rowtype;today date;year integer;years integer;
 event_key text;post uuid;scope jsonb;dojo_name text;suffix text;
begin
 if target_source is null then raise exception using errcode='22023',message='Reviewed dojo source required';end if;
 select * into config from community_private.celebration_settings where singleton for share;
 if not found or not config.enabled or config.system_author is null then
  raise exception using errcode='55000',message='Automatic celebrations are disabled';end if;
 -- Match source review's catalog-before-source order. Freeze catalog edits and
 -- source corrections until publication commits; serialize retries on the source.
 lock table public.classes,public.dojos in share mode;
 lock table community_private.dojo_establishment_sources in share mode;
 select * into source from community_private.dojo_establishment_sources where source_id=target_source for update;
 if not found or community_private.verified_dojo_establishment_date(target_source) is null then
  raise exception using errcode='22023',message='Current reviewed dojo source required';end if;
 if exists(select from jsonb_array_elements(source.scope_snapshot)s
  where (s->>'dojo_active')::boolean is distinct from true or (s->>'class_active')::boolean is distinct from true) then
  raise exception using errcode='42501',message='All reviewed dojo scopes must be active';end if;
 perform 1 from public.profiles where id=config.system_author and account_status='active' and date_of_passing is null for update;
 if not found then raise exception using errcode='42501',message='Configured system author unavailable';end if;
 today:=(clock_timestamp() at time zone 'Asia/Jakarta')::date;year:=extract(year from today)::integer;
 event_key:='dojo_anniversary:'||target_source::text||':'||year::text;
 select * into prior from community_private.dojo_celebration_occurrences where source_id=target_source and event_year=year;
 if prior.post_id is not null then return jsonb_build_object('post_id',prior.post_id,'event_key',event_key,'created',false);end if;
 years:=year-extract(year from source.established_date)::integer;
 if years<1 or not public.memorial_anniversary_matches(source.established_date,today) then
  raise exception using errcode='22023',message='Only completed dojo anniversaries due today may be published';end if;
 select string_agg(name,' / ' order by name) into dojo_name
 from (select distinct s->>'dojo_name' name from jsonb_array_elements(source.scope_snapshot)s)names;
 suffix:=case when years%100 between 11 and 13 then 'th' when years%10=1 then 'st' when years%10=2 then 'nd' when years%10=3 then 'rd' else 'th' end;
 insert into public.announcements(title,message,class_id,created_by,published,announcement_type)
 values('Happy '||years::text||suffix||' Anniversary, '||dojo_name||'!',
  'Celebrating '||years::text||case when years=1 then ' year' else ' years' end||' of martial arts training and community. From everyone at Jingwuguan Seibukan.',
  null,config.system_author,false,'general') returning id into post;
 insert into community_private.posts(announcement_id,event_date,historical) values(post,today,false);
 insert into community_private.sources(source_key,post_id,revision) values(event_key,post,1);
 for scope in select value from jsonb_array_elements(source.scope_snapshot) loop
  insert into community_private.scopes(post_id,class_id,dojo_id) values(post,(scope->>'class_id')::uuid,(scope->>'dojo_id')::uuid);
  insert into public.announcement_recipient_classes(announcement_id,class_id) values(post,(scope->>'class_id')::uuid) on conflict do nothing;
 end loop;
 insert into community_private.dojo_celebration_occurrences(source_id,event_year,event_date,post_id,source_date,source_version,scope_snapshot)
 values(target_source,year,today,post,source.established_date,source.version,source.scope_snapshot);
 if (clock_timestamp() at time zone 'Asia/Jakarta')::date<>today then
  raise exception using errcode='40001',message='School date changed; retry';end if;
 update public.announcements set published=true where id=post;
 return jsonb_build_object('post_id',post,'event_key',event_key,'created',true);
end$$;

-- Owner-only preview of verified due sources, including already-published status.
-- Returning completed occurrences makes retry/reconciliation visible without
-- inviting republishing corrected content. Publication always revalidates itself.
create function community_private.due_dojo_celebrations(after_source uuid default null,page_size integer default 50) returns jsonb
language plpgsql stable security definer set search_path=pg_catalog as $$
declare today date:=(current_timestamp at time zone 'Asia/Jakarta')::date;items jsonb;more boolean;last_item jsonb;
begin
 if page_size is null or page_size not between 1 and 100 then
  raise exception using errcode='22023',message='Invalid dojo anniversary page';end if;
 with candidates as (
  select s.* from community_private.dojo_establishment_sources s
  where (after_source is null or s.source_id>after_source)
   and community_private.verified_dojo_establishment_date(s.source_id) is not null
   and extract(year from s.established_date)<extract(year from today)
   and public.memorial_anniversary_matches(s.established_date,today)
   and not exists(select from jsonb_array_elements(s.scope_snapshot)x
    where (x->>'dojo_active')::boolean is distinct from true or (x->>'class_active')::boolean is distinct from true)
  order by s.source_id limit page_size+1
 ), numbered as (select *,row_number() over(order by source_id) position from candidates)
 select coalesce(jsonb_agg(jsonb_build_object('source_id',s.source_id,'event_date',today,
  'event_key','dojo_anniversary:'||s.source_id::text||':'||extract(year from today)::integer::text,
  'completed_years',extract(year from today)::integer-extract(year from s.established_date)::integer,
  'source_version',s.version,'scopes',s.scope_snapshot,
  'post_id',o.post_id,'needs_review',case when o.post_id is null then false else not community_private.dojo_celebration_source_current(o.post_id) end
 ) order by s.source_id) filter(where s.position<=page_size),'[]'::jsonb),count(*)>page_size into items,more
 from numbered s left join community_private.dojo_celebration_occurrences o
 on o.source_id=s.source_id and o.event_year=extract(year from today)::integer;
 last_item:=items->(jsonb_array_length(items)-1);
 return jsonb_build_object('event_date',today,'dojos',items,'next_source',case when more then last_item->'source_id' end);
end$$;

create or replace function community_private.can_read(target_post uuid) returns boolean
language sql stable security definer set search_path=pg_catalog as $$
 select coalesce(public.is_active_app_user(auth.uid()),false) and exists(
  select from community_private.posts p join public.announcements a on a.id=p.announcement_id
  where p.announcement_id=target_post and not p.retracted and a.published
   and community_private.assessment_source_current(target_post)
   and community_private.celebration_source_current(target_post)
   and community_private.dojo_celebration_source_current(target_post)
   and (public.is_active_super_admin(auth.uid()) or public.can_view_announcement(a.id,a.class_id) or community_private.can_moderate(a.id))
   and (community_private.can_moderate(target_post) or exists(
    select from community_private.scopes s join public.class_memberships m
     on m.class_id=s.class_id and m.dojo_id=s.dojo_id
    where s.post_id=target_post and m.user_id=auth.uid() and m.status::text in('active','break','break_1','break_2'))));
$$;
create or replace function community_private.notify_wall_published(target_post uuid) returns integer
language plpgsql security definer set search_path=pg_catalog as $$
declare item record;recipient uuid;created_count integer:=0;
begin
 if exists(select from community_private.dojo_celebration_occurrences where post_id=target_post) then return 0;end if;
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
revoke all on function community_private.freeze_published_dojo_source(),community_private.dojo_celebration_source_current(uuid),
 community_private.publish_due_dojo_celebration(uuid),community_private.due_dojo_celebrations(uuid,integer),community_private.can_read(uuid),community_private.notify_wall_published(uuid)
 from public,anon,authenticated,service_role;
commit;
