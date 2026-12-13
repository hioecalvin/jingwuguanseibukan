-- LOCAL DESIGN ONLY. Apply after publication and publishing-context designs.
-- Reservations charge uncertain uploads too. No automatic expiry/deletion:
-- cleanup needs a separate durable exclusion protocol with publication.
begin;
create table community_private.photo_upload_reservations (
 actor_id uuid not null references public.profiles(id),request_id uuid not null,
 content_sha256 text not null check(content_sha256~'^[0-9a-f]{64}$'),
 byte_size integer not null check(byte_size between 1 and 4194304),
 object_path text not null unique,created_at timestamptz not null default clock_timestamp(),
 primary key(actor_id,request_id,content_sha256),
 check(object_path=actor_id::text||'/'||request_id::text||'/'||content_sha256||'.jpg')
);
alter table community_private.photo_upload_reservations enable row level security;
alter table community_private.photo_upload_reservations force row level security;
revoke all on community_private.photo_upload_reservations from public,anon,authenticated,service_role;
create trigger community_photo_reservation_immutable before update or delete on community_private.photo_upload_reservations
for each row execute function community_private.immutable_audit();
-- Permanent exclusion marker for separately reviewed cleanup. Marking does not
-- remove a Storage object or release reserved quota.
create table community_private.photo_upload_quarantines (
 object_path text primary key references community_private.photo_upload_reservations(object_path),
 review_reference text not null check(length(btrim(review_reference)) between 1 and 2048 and review_reference!~'[[:cntrl:]]'),
 observed_storage_id uuid,observed_metadata jsonb,
 quarantined_at timestamptz not null default clock_timestamp(),
 check((observed_storage_id is null)=(observed_metadata is null))
);
alter table community_private.photo_upload_quarantines enable row level security;
alter table community_private.photo_upload_quarantines force row level security;
revoke all on community_private.photo_upload_quarantines from public,anon,authenticated,service_role;
create trigger community_photo_quarantine_immutable before update or delete on community_private.photo_upload_quarantines
for each row execute function community_private.immutable_audit();

create function public.reserve_wall_photo_upload(request_id uuid,content_sha256 text,byte_size integer,selected_scopes jsonb) returns text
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
  if prior.byte_size<>byte_size then raise exception using errcode='40001',message='Photo reservation changed';end if;
  return prior.object_path;
 end if;
 if exists(select from community_private.publication_requests p where p.actor_id=actor and p.request_id=reserve_wall_photo_upload.request_id) then
  raise exception using errcode='40001',message='Draft already published';end if;
 select count(*),coalesce(sum(r.byte_size),0) into amount,total from community_private.photo_upload_reservations r
 where r.actor_id=actor and r.request_id=reserve_wall_photo_upload.request_id;
 if amount>=6 or total+byte_size>20971520 then raise exception using errcode='54000',message='Draft photo limit reached';end if;
 path:=actor::text||'/'||request_id::text||'/'||content_sha256||'.jpg';
 insert into community_private.photo_upload_reservations values(actor,request_id,content_sha256,byte_size,path,clock_timestamp());
 return path;
end$$;
revoke all on function public.reserve_wall_photo_upload(uuid,text,integer,jsonb) from public,anon,authenticated,service_role;
grant execute on function public.reserve_wall_photo_upload(uuid,text,integer,jsonb) to authenticated;

create function community_private.require_reserved_wall_photo() returns trigger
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
  raise exception using errcode='40001',message='Draft already published';end if;
 perform 1 from storage.objects o where o.bucket_id='wall-post-photos' and o.name=new.object_path
  and o.metadata->>'mimetype'='image/jpeg' and (o.metadata->>'size')::bigint=reservation.byte_size for share;
 if not found then raise exception using errcode='22023',message='Reserved photo upload unavailable';end if;
 return new;
end$$;
revoke all on function community_private.require_reserved_wall_photo() from public,anon,authenticated,service_role;
create trigger community_require_reserved_wall_photo before insert on community_private.post_images
for each row execute function community_private.require_reserved_wall_photo();
commit;
