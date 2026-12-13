-- LOCAL DESIGN/ACCEPTANCE ONLY. Not in the deployment migration directory.
-- Requires reconciled app identity/profile readers and a reviewed publication writer.
-- Existing announcements remain the single content record. Nothing is published here.
begin;
create schema community_private;
revoke all on schema community_private from public,anon,authenticated,service_role;

create table community_private.posts (
 announcement_id uuid primary key references public.announcements(id) on delete restrict,
 event_date date not null,
 event_time time,
 event_timezone text not null default 'Asia/Jakarta' check(event_timezone='Asia/Jakarta'),
 recorded_at timestamptz not null default clock_timestamp(),
 source_revision integer not null default 1 check(source_revision>0),
 historical boolean not null default false,
 retracted boolean not null default false
);
-- A batch announcement can represent many assessment sources without copies.
create table community_private.sources (
 source_key text primary key,
 post_id uuid not null references community_private.posts(announcement_id),
 revision integer not null check(revision>0),
 revoked boolean not null default false
);
create index community_source_post on community_private.sources(post_id);
create table community_private.scopes (
 post_id uuid not null references community_private.posts(announcement_id) on delete restrict,
 class_id uuid not null references public.classes(id),
 dojo_id uuid not null references public.dojos(id),
 primary key(post_id,class_id,dojo_id)
);
create table community_private.tags (
 post_id uuid not null references community_private.posts(announcement_id) on delete restrict,
 member_id uuid not null references public.profiles(id),
 primary key(post_id,member_id)
);
create table community_private.likes (
 post_id uuid not null references community_private.posts(announcement_id),
 member_id uuid not null references public.profiles(id),
 primary key(post_id,member_id)
);
create table community_private.comments (
 id uuid primary key default gen_random_uuid(),
 post_id uuid not null references community_private.posts(announcement_id),
 member_id uuid not null references public.profiles(id),
 body text not null check(length(btrim(body)) between 1 and 2000),
 version integer not null default 1 check(version>0),
 deleted boolean not null default false,
 created_at timestamptz not null default clock_timestamp(),
 edited_at timestamptz
);
create index community_comments_page on community_private.comments(post_id,created_at desc,id desc) where not deleted;
create index community_member_wall on community_private.tags(member_id,post_id);
create index community_dojo_wall on community_private.scopes(dojo_id,post_id);
create table community_private.post_images (
 post_id uuid not null references community_private.posts(announcement_id),
 position integer not null check(position between 1 and 6),
 object_path text not null unique,
 primary key(post_id,position)
);
create table community_private.comment_audit (
 id bigint generated always as identity primary key,
 comment_id uuid not null references community_private.comments(id),
 actor_id uuid not null references public.profiles(id),
 operation text not null check(operation in ('create','edit','delete','moderate')),
 previous_body text,
 new_body text,
 version integer not null,
 recorded_at timestamptz not null default clock_timestamp()
);
create table community_private.event_date_audit (
 id bigint generated always as identity primary key,
 post_id uuid not null references community_private.posts(announcement_id),
 actor_id uuid not null references public.profiles(id),
 previous_date date not null,
 previous_time time,
 new_date date not null,
 new_time time,
 revision integer not null,
 recorded_at timestamptz not null default clock_timestamp()
);
create function community_private.immutable_audit() returns trigger
language plpgsql set search_path=pg_catalog as $$begin raise exception 'Wall audit is immutable';end$$;
create trigger community_comment_audit_immutable before update or delete on community_private.comment_audit
for each row execute function community_private.immutable_audit();
create trigger community_event_date_audit_immutable before update or delete on community_private.event_date_audit
for each row execute function community_private.immutable_audit();
create function community_private.preserve_recorded_at() returns trigger
language plpgsql set search_path=pg_catalog as $$begin
 if new.recorded_at is distinct from old.recorded_at then raise exception 'Original posting timestamp is immutable';end if;
 return new;
end$$;
create trigger community_post_recorded_at before update on community_private.posts
for each row execute function community_private.preserve_recorded_at();
create function community_private.validate_scope() returns trigger
language plpgsql set search_path=pg_catalog as $$begin
 if not exists(select from public.dojos d where d.id=new.dojo_id and d.class_id=new.class_id) then
  raise exception 'Dojo does not belong to selected class';end if;
 return new;
end$$;
create trigger community_scope_matches before insert or update on community_private.scopes
for each row execute function community_private.validate_scope();

-- Caller-bound helpers are private: no browser can probe another user's access.
create function community_private.can_moderate(target_post uuid) returns boolean
language sql stable security definer set search_path=pg_catalog as $$
 select coalesce(public.is_active_app_user(auth.uid()),false) and (
  coalesce(public.is_active_super_admin(auth.uid()),false) or (
   exists(select from community_private.scopes s where s.post_id=target_post)
   and not exists(select from community_private.scopes s where s.post_id=target_post and not exists(
    select from public.dojo_admin_assignments a where a.user_id=auth.uid() and a.active
     and a.dojo_id=s.dojo_id and a.class_id=s.class_id))));
$$;
create function community_private.can_read(target_post uuid) returns boolean
language sql stable security definer set search_path=pg_catalog as $$
 select coalesce(public.is_active_app_user(auth.uid()),false) and exists(
  select from community_private.posts p join public.announcements a on a.id=p.announcement_id
  where p.announcement_id=target_post and not p.retracted and a.published
   and (public.is_active_super_admin(auth.uid()) or public.can_view_announcement(a.id,a.class_id) or community_private.can_moderate(a.id))
   and (community_private.can_moderate(target_post) or exists(
    select from community_private.scopes s join public.class_memberships m
     on m.class_id=s.class_id and m.dojo_id=s.dojo_id
    where s.post_id=target_post and m.user_id=auth.uid() and m.status::text in('active','break','break_1','break_2'))));
$$;
create function community_private.can_comment(target_post uuid) returns boolean
language sql stable security definer set search_path=pg_catalog as $$
 select community_private.can_read(target_post) and (
  public.is_active_super_admin(auth.uid()) or exists(
   select from community_private.scopes s join public.class_memberships m on m.class_id=s.class_id and m.dojo_id=s.dojo_id
   join public.classes c on c.id=m.class_id
   where s.post_id=target_post and m.user_id=auth.uid() and m.status::text='active' and c.is_active));
$$;
create function community_private.lock_context(target_post uuid) returns void
language plpgsql security definer set search_path=pg_catalog as $$begin
 if auth.uid() is null then raise exception using errcode='42501',message='Sign in required';end if;
 -- Status/assignment revocation cannot slip between authorization and the write.
 perform p.id from public.profiles p where p.id=auth.uid() for share;
 perform a.user_id from public.dojo_admin_assignments a where a.user_id=auth.uid() for share;
 perform m.id from public.class_memberships m where m.user_id=auth.uid() order by m.id for share;
 perform p.announcement_id from community_private.posts p where p.announcement_id=target_post for update;
 perform a.id from public.announcements a where a.id=target_post for share;
 perform s.post_id from community_private.scopes s where s.post_id=target_post for share;
 if not community_private.can_read(target_post) then raise exception using errcode='42501',message='Post unavailable';end if;
end$$;

create function public.get_wall_post(target_post uuid) returns jsonb
language plpgsql stable security definer set search_path=pg_catalog as $$
declare result jsonb;
begin
 if not community_private.can_read(target_post) then return null;end if;
 select jsonb_build_object('id',a.id,'title',a.title,'description',a.message,'event_date',p.event_date,
  'event_time',p.event_time,'event_timezone',p.event_timezone,'recorded_at',p.recorded_at,
  'historical',p.historical,'revision',p.source_revision,
  'like_count',(select count(*) from community_private.likes l where l.post_id=a.id),
  'liked',exists(select from community_private.likes l where l.post_id=a.id and l.member_id=auth.uid()),
  'comment_count',(select count(*) from community_private.comments c where c.post_id=a.id and not c.deleted),
  'can_comment',community_private.can_comment(a.id),'can_moderate',community_private.can_moderate(a.id),
  'photos',coalesce((select jsonb_agg(i.position order by i.position) from community_private.post_images i where i.post_id=a.id),'[]'::jsonb),
  'tagged_members',coalesce((select jsonb_agg(jsonb_build_object('member_id',r.registration_number,'name',r.full_name) order by r.full_name,r.id)
    from community_private.tags t join public.profiles r on r.id=t.member_id where t.post_id=a.id
    and public.get_member_profile_by_js_id(r.registration_number) is not null),'[]'::jsonb)) into result
 from public.announcements a join community_private.posts p on p.announcement_id=a.id where a.id=target_post;
 return result;
end$$;
-- Administrative event date/time is distinct from immutable actual posting time.
-- Source-linked grading/enrollment/celebration dates can only change with their source.
create function public.revise_wall_event_time(target_post uuid,expected_revision integer,new_date date,new_time time default null) returns jsonb
language plpgsql security definer set search_path=pg_catalog as $$
declare p community_private.posts%rowtype;local_now timestamp:=clock_timestamp() at time zone 'Asia/Jakarta';
begin
 perform community_private.lock_context(target_post);
 if not community_private.can_moderate(target_post) then raise exception using errcode='42501',message='Assigned Dojo Admin or Super Admin required';end if;
 select * into strict p from community_private.posts where announcement_id=target_post;
 if exists(select from community_private.sources s where s.post_id=target_post) then
  raise exception using errcode='42501',message='Correct the official source record instead';end if;
 if expected_revision is null or expected_revision<>p.source_revision then raise exception using errcode='40001',message='Post changed; refresh first';end if;
 if new_date is null or not isfinite(new_date) or new_date<date '0001-01-01' or new_date>local_now::date
  or (new_time is not null and new_date+new_time>local_now) then
  raise exception using errcode='22023',message='Enter the actual event date and an optional past time';end if;
 if new_date=p.event_date and new_time is not distinct from p.event_time then return public.get_wall_post(target_post);end if;
 insert into community_private.event_date_audit(post_id,actor_id,previous_date,previous_time,new_date,new_time,revision)
  values(target_post,auth.uid(),p.event_date,p.event_time,new_date,new_time,p.source_revision+1);
 update community_private.posts set event_date=new_date,event_time=new_time,source_revision=p.source_revision+1,
  historical=p.historical or new_date<local_now::date or (new_time is not null and new_date+new_time<local_now)
  where announcement_id=target_post;
 return public.get_wall_post(target_post);
end$$;
create function public.set_wall_like(target_post uuid,liked boolean) returns jsonb
language plpgsql security definer set search_path=pg_catalog as $$begin
 perform community_private.lock_context(target_post);
 if liked is null then raise exception using errcode='22023',message='Choose like or unlike';end if;
 if liked then insert into community_private.likes values(target_post,auth.uid()) on conflict do nothing;
 else delete from community_private.likes where post_id=target_post and member_id=auth.uid();end if;
 return public.get_wall_post(target_post);
end$$;
create function public.get_wall_comments(target_post uuid,before_created timestamptz default null,before_id uuid default null,page_size integer default 25) returns jsonb
language plpgsql stable security definer set search_path=pg_catalog as $$
declare items jsonb; more boolean; last_item jsonb;
begin
 if not community_private.can_read(target_post) then return null;end if;
 if page_size is null or page_size not between 1 and 50 or (before_created is null)<>(before_id is null) then
  raise exception using errcode='22023',message='Invalid comment page';end if;
 with candidates as (
  select c.*,p.registration_number,p.full_name,
   public.get_member_profile_by_js_id(p.registration_number) is not null as author_visible
  from community_private.comments c join public.profiles p on p.id=c.member_id
  where c.post_id=target_post and not c.deleted and (before_created is null or (c.created_at,c.id)<(before_created,before_id))
  order by c.created_at desc,c.id desc limit page_size+1
 ), numbered as (select *,row_number() over(order by created_at desc,id desc) position from candidates)
 select coalesce(jsonb_agg(jsonb_build_object('id',id,'body',body,'version',version,'created_at',created_at,
  'is_mine',member_id=auth.uid(),'author_name',case when author_visible then full_name else 'Member' end,
  'author_member_id',case when author_visible then registration_number end) order by created_at desc,id desc) filter(where position<=page_size),'[]'::jsonb),
  count(*)>page_size into items,more from numbered;
 last_item:=items->(jsonb_array_length(items)-1);
 return jsonb_build_object('comments',items,'next_cursor',case when more then jsonb_build_object('created_at',last_item->'created_at','id',last_item->'id') end);
end$$;
create function public.get_wall_page(wall_kind text,target_record uuid default null,before_date date default null,before_id uuid default null,page_size integer default 25) returns jsonb
language plpgsql stable security definer set search_path=pg_catalog as $$
declare items jsonb;more boolean;last_item jsonb;
begin
 if not coalesce(public.is_active_app_user(auth.uid()),false) then raise exception using errcode='42501',message='Sign in required';end if;
 if wall_kind is null or wall_kind not in('home','member','dojo') or page_size is null or page_size not between 1 and 50
  or (before_date is null)<>(before_id is null) or ((wall_kind='home')<>(target_record is null)) then
  raise exception using errcode='22023',message='Invalid wall page';end if;
 if wall_kind='member' and not exists(select from public.profiles p where p.id=target_record
  and public.get_member_profile_by_js_id(p.registration_number) is not null) then return null;end if;
 with candidates as (
  select p.* from community_private.posts p where community_private.can_read(p.announcement_id)
   and (before_date is null or (p.event_date,p.announcement_id)<(before_date,before_id))
   and ((wall_kind='home' and not p.historical)
    or (wall_kind='member' and exists(select from community_private.tags t where t.post_id=p.announcement_id and t.member_id=target_record))
    or (wall_kind='dojo' and exists(select from community_private.scopes s where s.post_id=p.announcement_id and s.dojo_id=target_record)))
  order by p.event_date desc,p.announcement_id desc limit page_size+1
 ), numbered as (select *,row_number() over(order by event_date desc,announcement_id desc) position from candidates)
 select coalesce(jsonb_agg(public.get_wall_post(announcement_id) order by event_date desc,announcement_id desc)
  filter(where position<=page_size),'[]'::jsonb),count(*)>page_size into items,more from numbered;
 last_item:=items->(jsonb_array_length(items)-1);
 return jsonb_build_object('posts',items,'next_cursor',case when more then jsonb_build_object('event_date',last_item->'event_date','id',last_item->'id') end);
end$$;
create function public.save_wall_comment(target_post uuid,comment_id uuid,expected_version integer,comment_body text) returns jsonb
language plpgsql security definer set search_path=pg_catalog as $$
declare c community_private.comments%rowtype; cleaned text:=btrim(comment_body);
begin
 perform community_private.lock_context(target_post);
 if not community_private.can_comment(target_post) then raise exception using errcode='42501',message='Active membership required';end if;
 if cleaned is null or length(cleaned) not between 1 and 2000 or expected_version is null then
  raise exception using errcode='22023',message='Enter a comment of 1 to 2000 characters';end if;
 if comment_id is null or expected_version=0 then
  if expected_version<>0 then raise exception using errcode='40001',message='Refresh comments';end if;
  -- A browser-generated UUID makes a retry of the same creation idempotent.
  if comment_id is not null then
   select * into c from community_private.comments x where x.id=comment_id;
   if found then
    if c.member_id<>auth.uid() or c.post_id<>target_post then raise exception using errcode='42501',message='Comment unavailable';end if;
    if c.deleted or c.version<>1 or c.body<>cleaned then raise exception using errcode='40001',message='Comment changed; refresh first';end if;
    return jsonb_build_object('id',c.id,'version',c.version,'body',c.body);
   end if;
  end if;
  insert into community_private.comments(id,post_id,member_id,body) values(coalesce(comment_id,gen_random_uuid()),target_post,auth.uid(),cleaned) returning * into c;
  insert into community_private.comment_audit(comment_id,actor_id,operation,new_body,version) values(c.id,auth.uid(),'create',cleaned,1);
 else
  select * into c from community_private.comments x where x.id=comment_id and x.post_id=target_post for update;
  if not found or c.member_id<>auth.uid() or c.deleted then raise exception using errcode='42501',message='Comment unavailable';end if;
  if c.version<>expected_version then raise exception using errcode='40001',message='Comment changed; refresh first';end if;
  insert into community_private.comment_audit(comment_id,actor_id,operation,previous_body,new_body,version)
   values(c.id,auth.uid(),'edit',c.body,cleaned,c.version+1);
  update community_private.comments set body=cleaned,version=c.version+1,edited_at=clock_timestamp() where id=c.id returning * into c;
 end if;
 return jsonb_build_object('id',c.id,'version',c.version,'body',c.body);
end$$;
create function public.delete_wall_comment(target_post uuid,comment_id uuid,expected_version integer) returns boolean
language plpgsql security definer set search_path=pg_catalog as $$
declare c community_private.comments%rowtype;
begin
 perform community_private.lock_context(target_post);
 select * into c from community_private.comments x where x.id=comment_id and x.post_id=target_post for update;
 if not found or c.deleted or not (c.member_id=auth.uid() or community_private.can_moderate(target_post)) then
  raise exception using errcode='42501',message='Comment unavailable';end if;
 if expected_version is null or c.version<>expected_version then raise exception using errcode='40001',message='Comment changed; refresh first';end if;
 insert into community_private.comment_audit(comment_id,actor_id,operation,previous_body,version)
  values(c.id,auth.uid(),case when c.member_id=auth.uid() then 'delete' else 'moderate' end,c.body,c.version+1);
 update community_private.comments set deleted=true,version=c.version+1,edited_at=clock_timestamp() where id=c.id;
 return true;
end$$;

-- No direct table/sequence access, even for service_role. Publication is not wired.
do $$declare item text;begin
 foreach item in array array['posts','sources','scopes','tags','likes','comments','comment_audit','event_date_audit','post_images'] loop
  execute format('alter table community_private.%I enable row level security',item);
  execute format('alter table community_private.%I force row level security',item);
 end loop;
end$$;
revoke all on all tables in schema community_private from public,anon,authenticated,service_role;
revoke all on all sequences in schema community_private from public,anon,authenticated,service_role;
revoke all on all functions in schema community_private from public,anon,authenticated,service_role;
revoke all on function public.get_wall_post(uuid),public.set_wall_like(uuid,boolean),
 public.save_wall_comment(uuid,uuid,integer,text),public.delete_wall_comment(uuid,uuid,integer),
 public.revise_wall_event_time(uuid,integer,date,time),
 public.get_wall_comments(uuid,timestamptz,uuid,integer),public.get_wall_page(text,uuid,date,uuid,integer) from public,anon,authenticated,service_role;
grant execute on function public.get_wall_post(uuid),public.set_wall_like(uuid,boolean),
 public.save_wall_comment(uuid,uuid,integer,text),public.delete_wall_comment(uuid,uuid,integer),
 public.revise_wall_event_time(uuid,integer,date,time),
 public.get_wall_comments(uuid,timestamptz,uuid,integer),public.get_wall_page(text,uuid,date,uuid,integer) to authenticated;
commit;
