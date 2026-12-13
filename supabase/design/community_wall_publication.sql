-- LOCAL DESIGN ONLY. Requires full-schema/staging review before migration or activation.
-- Announcements remain the sole content record. Insert unpublished, attach audience,
-- then publish in the same transaction so legacy triggers cannot see an unscoped post.
begin;
create table community_private.publication_requests (
 actor_id uuid not null references public.profiles(id),
 request_id uuid not null,
 post_id uuid not null unique references community_private.posts(announcement_id),
 payload jsonb not null,
 recorded_at timestamptz not null default clock_timestamp(),
 primary key(actor_id,request_id)
);
alter table community_private.publication_requests enable row level security;
alter table community_private.publication_requests force row level security;
revoke all on community_private.publication_requests from public,anon,authenticated,service_role;
create trigger community_publication_audit_immutable before update or delete on community_private.publication_requests
for each row execute function community_private.immutable_audit();

-- Restrictive policies also cover broad legacy permissive policies. Historical posts
-- are available through the wall reader, not resurfaced as freshly created Home notices.
create function public.wall_allows_announcement_read(target_id uuid) returns boolean
language sql stable security definer set search_path=pg_catalog as $$
 select not exists(select from community_private.posts p where p.announcement_id=target_id)
 or exists(select from community_private.posts p where p.announcement_id=target_id
  and not p.historical and community_private.can_read(target_id));
$$;
create function public.is_ordinary_announcement(target_id uuid) returns boolean
language sql stable security definer set search_path=pg_catalog as $$
 select not exists(select from community_private.posts p where p.announcement_id=target_id);
$$;
revoke all on function public.wall_allows_announcement_read(uuid),public.is_ordinary_announcement(uuid) from public,anon;
grant execute on function public.wall_allows_announcement_read(uuid),public.is_ordinary_announcement(uuid) to authenticated,service_role;
create policy community_announcement_read_boundary on public.announcements as restrictive for select to authenticated
using(public.wall_allows_announcement_read(id));
create policy community_announcement_update_boundary on public.announcements as restrictive for update to authenticated
using(public.is_ordinary_announcement(id)) with check(public.is_ordinary_announcement(id));
create policy community_announcement_delete_boundary on public.announcements as restrictive for delete to authenticated
using(public.is_ordinary_announcement(id));
create policy community_notification_read_boundary on public.notifications as restrictive for select to authenticated
using(reference_type is distinct from 'announcement' or public.wall_allows_announcement_read(reference_id));

create function community_private.notify_wall_published(target_post uuid) returns integer
language plpgsql security definer set search_path=pg_catalog as $$
declare item record;recipient uuid;created_count integer:=0;
begin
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

create function public.publish_wall_post(request_id uuid,post_title text,post_body text,event_date date,event_time time,
 selected_scopes jsonb,tagged_member_ids uuid[] default '{}'::uuid[],photo_paths text[] default '{}'::text[]) returns jsonb
language plpgsql security definer set search_path=pg_catalog as $$
declare actor uuid:=auth.uid();school_now timestamp:=clock_timestamp() at time zone 'Asia/Jakarta';
 normalized_scopes jsonb;normalized_tags uuid[];payload jsonb;previous community_private.publication_requests%rowtype;
 new_post uuid;scope record;member_record uuid;historical boolean;photo text;photo_bytes bigint;total_photo_bytes bigint:=0;
begin
 if actor is null then raise exception using errcode='42501',message='Sign in required';end if;
 -- Serialize requests by author, including their first request; keep identity and
 -- assigned scopes stable until commit. No Auth account creation or role changes.
 perform p.id from public.profiles p where p.id=actor for update;
 if not coalesce(public.is_active_app_user(actor),false) then raise exception using errcode='42501',message='Account unavailable';end if;
 perform a.user_id from public.dojo_admin_assignments a where a.user_id=actor order by a.class_id,a.dojo_id for share;
 if request_id is null or length(btrim(post_title)) not between 1 and 200 or post_title is null
  or length(btrim(post_body)) not between 1 and 10000 or post_body is null
  or event_date is null or not isfinite(event_date) or event_date>school_now::date
  or (event_date=school_now::date and event_time>school_now::time)
  or selected_scopes is null or jsonb_typeof(selected_scopes)<>'array'
  or tagged_member_ids is null or coalesce(array_ndims(tagged_member_ids),1)<>1
  or cardinality(tagged_member_ids)>100 or array_position(tagged_member_ids,null) is not null
  or photo_paths is null or coalesce(array_ndims(photo_paths),1)<>1 or cardinality(photo_paths)>6
  or array_position(photo_paths,null) is not null then
  raise exception using errcode='22023',message='Invalid wall post';end if;
 if jsonb_array_length(selected_scopes) not between 1 and 20 then raise exception using errcode='22023',message='Select up to 20 dojos';end if;
 if exists(select from jsonb_array_elements(selected_scopes) s where jsonb_typeof(s)<>'object'
   or not (s ? 'classId' and s ? 'dojoId') or (s-'classId'-'dojoId')<>'{}'::jsonb
   or jsonb_typeof(s->'classId')<>'string' or jsonb_typeof(s->'dojoId')<>'string') then
  raise exception using errcode='22023',message='Invalid scope';end if;
 -- UUID casts reject arbitrary identifiers before any insert.
 select jsonb_agg(jsonb_build_object('classId',s.class_id,'dojoId',s.dojo_id) order by s.class_id,s.dojo_id)
 into normalized_scopes from (select distinct (x->>'classId')::uuid class_id,(x->>'dojoId')::uuid dojo_id from jsonb_array_elements(selected_scopes)x)s;
 select coalesce(array_agg(distinct x order by x),'{}'::uuid[]) into normalized_tags from unnest(tagged_member_ids)x;
 for scope in select (s->>'classId')::uuid class_id,(s->>'dojoId')::uuid dojo_id from jsonb_array_elements(normalized_scopes)s loop
  perform d.id from public.dojos d where d.id=scope.dojo_id and d.class_id=scope.class_id for share;
  if not found then raise exception using errcode='22023',message='Dojo does not belong to class';end if;
  if not coalesce(public.is_active_super_admin(actor),false) and not exists(
   select from public.dojo_admin_assignments a where a.user_id=actor and a.active and a.class_id=scope.class_id and a.dojo_id=scope.dojo_id) then
   raise exception using errcode='42501',message='Assigned Dojo Admin required for every selected dojo';end if;
 end loop;
 foreach member_record in array normalized_tags loop
  perform m.id from public.class_memberships m join jsonb_array_elements(normalized_scopes)s
   on m.class_id=(s->>'classId')::uuid and m.dojo_id=(s->>'dojoId')::uuid
   where m.user_id=member_record order by m.id for share of m;
  if not found then raise exception using errcode='42501',message='Tagged member is outside the selected dojos';end if;
 end loop;
 if (select count(distinct x) from unnest(photo_paths)x)<>cardinality(photo_paths) then raise exception using errcode='22023',message='Duplicate photo';end if;
 foreach photo in array photo_paths loop
  if photo !~ ('^'||actor::text||'/'||request_id::text||'/[0-9a-f]{64}\.jpg$') then
   raise exception using errcode='42501',message='Photo does not belong to this draft';end if;
  select (o.metadata->>'size')::bigint into photo_bytes from storage.objects o
   where o.bucket_id='wall-post-photos' and o.name=photo and o.metadata->>'mimetype'='image/jpeg'
   and (o.metadata->>'size')::bigint between 1 and 4194304 for share;
  if not found then raise exception using errcode='22023',message='Photo upload unavailable';end if;
  total_photo_bytes:=total_photo_bytes+photo_bytes;
 end loop;
 if total_photo_bytes>20971520 then raise exception using errcode='22023',message='Photos exceed 20 MiB';end if;
 payload:=jsonb_build_object('title',btrim(post_title),'body',btrim(post_body),'date',event_date,'time',event_time,'scopes',normalized_scopes,'tags',to_jsonb(normalized_tags),'photos',to_jsonb(photo_paths));
 select * into previous from community_private.publication_requests r where r.actor_id=actor and r.request_id=publish_wall_post.request_id;
 if found then
  if previous.payload<>payload then raise exception using errcode='40001',message='Request already used; reload the wall';end if;
  if public.get_wall_post(previous.post_id) is null then raise exception using errcode='40001',message='Post changed; reload the wall';end if;
  return public.get_wall_post(previous.post_id);
 end if;
 historical:=event_date<school_now::date or (event_time is not null and event_time<school_now::time);
 insert into public.announcements(title,message,class_id,created_by,published,announcement_type)
 values(btrim(post_title),btrim(post_body),null,actor,false,'general') returning id into new_post;
 insert into community_private.posts(announcement_id,event_date,event_time,historical) values(new_post,event_date,event_time,historical);
 insert into community_private.scopes select new_post,(s->>'classId')::uuid,(s->>'dojoId')::uuid from jsonb_array_elements(normalized_scopes)s;
 insert into public.announcement_recipient_classes(announcement_id,class_id) select distinct new_post,(s->>'classId')::uuid from jsonb_array_elements(normalized_scopes)s;
 insert into community_private.tags select new_post,x from unnest(normalized_tags)x;
 insert into community_private.post_images(post_id,position,object_path) select new_post,n::integer,x from unnest(photo_paths) with ordinality as photos(x,n);
 insert into community_private.publication_requests(actor_id,request_id,post_id,payload) values(actor,request_id,new_post,payload);
 update public.announcements set published=true where id=new_post;
 return public.get_wall_post(new_post);
end$$;
revoke all on function public.publish_wall_post(uuid,text,text,date,time,jsonb,uuid[],text[]) from public,anon,service_role;
grant execute on function public.publish_wall_post(uuid,text,text,date,time,jsonb,uuid[],text[]) to authenticated;

-- The canonical legacy notification function follows with one early wall branch.
-- Ordinary announcements/memorials/grading notices retain their existing body.
create or replace function public.notify_announcement_published(
  target_announcement_id uuid
)
returns integer
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  item record;
  recipient record;
  created_count integer := 0;
  target_classes jsonb;
begin
  if exists(select from community_private.posts p where p.announcement_id=target_announcement_id) then
    return community_private.notify_wall_published(target_announcement_id);
  end if;
  select announcement.id, announcement.title, announcement.message,
         announcement.class_id, announcement.published, announcement.announcement_type,
         class_data.name as class_name
  into item
  from public.announcements as announcement
  left join public.classes as class_data on class_data.id = announcement.class_id
  where announcement.id = target_announcement_id;

  if not found then raise exception 'Announcement not found'; end if;
  if item.published is not true then return 0; end if;

  select coalesce(jsonb_agg(recipient_class.class_id order by recipient_class.class_id), '[]'::jsonb)
  into target_classes
  from public.announcement_recipient_classes as recipient_class
  where recipient_class.announcement_id = item.id;

  for recipient in
    select distinct membership.user_id
    from public.class_memberships as membership
    join public.profiles as profile on profile.id = membership.user_id
    where membership.status in ('active','break','break_1','break_2')
      and profile.account_status = 'active'
      and profile.date_of_passing is null
      and (
        (
          jsonb_array_length(target_classes) > 0
          and exists (
            select 1 from public.announcement_recipient_classes as recipient_class
            where recipient_class.announcement_id = item.id
              and recipient_class.class_id = membership.class_id
          )
        )
        or (
          jsonb_array_length(target_classes) = 0
          and (item.class_id is null or membership.class_id = item.class_id)
        )
      )
  loop
    if not exists (
      select 1 from public.notifications as notification
      where notification.user_id = recipient.user_id
        and notification.notification_type = 'announcement_published'
        and notification.reference_type = 'announcement'
        and notification.reference_id = item.id
    ) then
      perform public.create_notification(
        recipient.user_id, 'announcement_published', item.title, item.message,
        'announcement', item.id,
        jsonb_build_object(
          'announcement_id', item.id,
          'announcement_type', item.announcement_type,
          'class_id', item.class_id,
          'class_name', item.class_name,
          'recipient_class_ids', target_classes
        )
      );
      created_count := created_count + 1;
    end if;
  end loop;
  return created_count;
end;
$$;


revoke all on function public.notify_announcement_published(uuid) from public,anon,authenticated;
grant execute on function public.notify_announcement_published(uuid) to service_role;
commit;
