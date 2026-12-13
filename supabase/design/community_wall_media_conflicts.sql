-- Separate compatibility follow-on. Frozen original wall package remains unchanged.
-- Application-level stale revisions must not signal retryable database serialization.
-- CREATE OR REPLACE retains existing ownership and grants; no data or policy changes.
begin;
create or replace function public.set_my_wallpaper(object_path text,expected_version integer) returns jsonb
language plpgsql security definer set search_path=pg_catalog as $$
declare actor uuid:=auth.uid();existing community_private.wallpapers%rowtype;begin
 perform 1 from public.profiles where id=actor for update;
 if not found or not coalesce(public.is_active_app_user(actor),false) then raise exception using errcode='42501',message='Account unavailable';end if;
 select * into existing from community_private.wallpapers where member_id=actor for update;
 if expected_version is null or expected_version<>coalesce(existing.version,0) then raise exception using errcode='PT409',message='Wallpaper changed; refresh first';end if;
 if object_path is not null then
  if object_path !~ ('^'||actor::text||'/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\.jpg$') then raise exception using errcode='22023',message='Upload your own wallpaper';end if;
  perform o.id from storage.objects o where o.bucket_id='member-wallpapers' and o.name=object_path
   and o.metadata->>'mimetype'='image/jpeg' and (o.metadata->>'size')::bigint between 1 and 5242880 for share;
  if not found then raise exception using errcode='22023',message='Wallpaper upload unavailable';end if;
 end if;
 insert into community_private.wallpapers(member_id,object_path,version) values(actor,object_path,expected_version+1)
 on conflict(member_id) do update set object_path=excluded.object_path,version=excluded.version,updated_at=clock_timestamp();
 return public.get_my_wallpaper();
end$$;
create or replace function public.reserve_wallpaper_upload(request_id uuid,byte_size integer,expected_version integer) returns text
language plpgsql security definer set search_path=pg_catalog as $$
declare actor uuid:=auth.uid();prior community_private.wallpaper_upload_reservations%rowtype;path text;
begin
 perform id from public.profiles where id=actor for update;
 if not found or not coalesce(public.is_active_app_user(actor),false) then raise exception using errcode='42501',message='Account unavailable';end if;
 if request_id is null or byte_size is null or byte_size not between 1 and 5242880 or expected_version is null or expected_version<0 then
  raise exception using errcode='22023',message='Invalid wallpaper reservation';end if;
 if expected_version<>coalesce((select version from community_private.wallpapers where member_id=actor),0) then
  raise exception using errcode='PT409',message='Wallpaper changed; refresh first';end if;
 path:=actor::text||'/'||request_id::text||'.jpg';
 if exists(select from community_private.wallpaper_upload_quarantines where object_path=path) then
  raise exception using errcode='55000',message='Wallpaper upload is no longer available';end if;
 select * into prior from community_private.wallpaper_upload_reservations r where r.actor_id=actor and r.request_id=reserve_wallpaper_upload.request_id;
 if found then
  if prior.byte_size<>byte_size then raise exception using errcode='PT409',message='Wallpaper reservation changed';end if;
  return prior.object_path;
 end if;
 insert into community_private.wallpaper_upload_reservations(actor_id,request_id,byte_size,object_path) values(actor,request_id,byte_size,path);
 return path;
end$$;
create or replace function public.reserve_wall_photo_upload(request_id uuid,content_sha256 text,byte_size integer,selected_scopes jsonb) returns text
language plpgsql security definer set search_path=pg_catalog as $$
declare actor uuid:=auth.uid();prior community_private.photo_upload_reservations%rowtype;total bigint;amount bigint;path text;
begin
 if actor is null then raise exception using errcode='42501',message='Sign in required';end if;
 -- Same first lock as publish_wall_post: capacity and draft sealing serialize.
 perform id from public.profiles where id=actor for update;
 if not coalesce(public.is_active_app_user(actor),false) then raise exception using errcode='42501',message='Account unavailable';end if;
 if request_id is null or content_sha256 is null or content_sha256!~'^[0-9a-f]{64}$' or byte_size is null or byte_size not between 1 and 4194304 then
  raise exception using errcode='22023',message='Invalid photo reservation';end if;
 perform a.user_id from public.dojo_admin_assignments a where a.user_id=actor order by a.class_id,a.dojo_id for share;
 -- Reuse the exact active publisher/every-selected-dojo validation.
 perform public.get_wall_tag_candidates(selected_scopes,'',null,1);
 if exists(select from community_private.photo_upload_quarantines q where q.object_path=actor::text||'/'||request_id::text||'/'||content_sha256||'.jpg') then
  raise exception using errcode='55000',message='Photo draft is no longer available';end if;
 select * into prior from community_private.photo_upload_reservations r
 where r.actor_id=actor and r.request_id=reserve_wall_photo_upload.request_id and r.content_sha256=reserve_wall_photo_upload.content_sha256;
 if found then
  if prior.byte_size<>byte_size then raise exception using errcode='PT409',message='Photo reservation changed';end if;
  return prior.object_path;
 end if;
 if exists(select from community_private.publication_requests p where p.actor_id=actor and p.request_id=reserve_wall_photo_upload.request_id) then
  raise exception using errcode='PT409',message='Draft already published';end if;
 select count(*),coalesce(sum(r.byte_size),0) into amount,total from community_private.photo_upload_reservations r
 where r.actor_id=actor and r.request_id=reserve_wall_photo_upload.request_id;
 if amount>=6 or total+byte_size>20971520 then raise exception using errcode='54000',message='Draft photo limit reached';end if;
 path:=actor::text||'/'||request_id::text||'/'||content_sha256||'.jpg';
 insert into community_private.photo_upload_reservations values(actor,request_id,content_sha256,byte_size,path,clock_timestamp());
 return path;
end$$;
create or replace function community_private.require_reserved_wall_photo() returns trigger
language plpgsql security definer set search_path=pg_catalog as $$
declare actor uuid:=auth.uid();reservation community_private.photo_upload_reservations%rowtype;
begin
 if actor is null then raise exception using errcode='42501',message='Photo owner required';end if;
 perform id from public.profiles where id=actor for update;
 if not coalesce(public.is_active_app_user(actor),false) then raise exception using errcode='42501',message='Account unavailable';end if;
 select * into reservation from community_private.photo_upload_reservations where object_path=new.object_path and actor_id=actor;
 if not found or not exists(select from public.announcements where id=new.post_id and created_by=actor and not published) then
  raise exception using errcode='42501',message='Reserved draft photo required';end if;
 if exists(select from community_private.photo_upload_quarantines where object_path=new.object_path) then
  raise exception using errcode='55000',message='Photo draft is no longer available';end if;
 if exists(select from community_private.publication_requests where actor_id=actor and request_id=reservation.request_id) then
  raise exception using errcode='PT409',message='Draft already published';end if;
 perform 1 from storage.objects o where o.bucket_id='wall-post-photos' and o.name=new.object_path
  and o.metadata->>'mimetype'='image/jpeg' and (o.metadata->>'size')::bigint=reservation.byte_size for share;
 if not found then raise exception using errcode='22023',message='Reserved photo upload unavailable';end if;
 return new;
end$$;
commit;
