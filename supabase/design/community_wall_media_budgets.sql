-- LOCAL DESIGN ONLY. Install after wallpapers, photo reservations and photo review.
-- Owner-reviewed caps have no invented business default. New reservations remain
-- OFF until an owner explicitly sets both caps and enables acceptance.
-- Reserved bytes are never released, including missing/late/quarantined uploads.
-- No Storage deletion, scheduled work, or automatic reconciliation is introduced.
begin;
-- Freeze existing reservations and Storage metadata while validating the baseline.
lock table community_private.photo_upload_reservations in share row exclusive mode;
lock table community_private.wallpapers in share row exclusive mode;
lock table storage.objects in share row exclusive mode;
do $$begin
 if exists(select from community_private.wallpapers where object_path is not null)
  or exists(select from storage.objects where bucket_id='member-wallpapers') then
  raise exception 'Existing wallpaper bytes require a separately reviewed accounting baseline';end if;
 if exists(select from storage.objects o where o.bucket_id='wall-post-photos' and
  not exists(select from community_private.photo_upload_reservations r where r.object_path=o.name
   and o.metadata->>'size'=r.byte_size::text and o.metadata->>'mimetype'='image/jpeg'))
  or exists(select from storage.objects where bucket_id='wall-post-photos' group by name having count(*)>1) then
  raise exception 'Existing photo bytes require a separately reviewed accounting baseline';end if;
end$$;

create table community_private.media_budget_settings (
 singleton boolean primary key default true check(singleton),
 accepting_uploads boolean not null default false,
 reservation_revision bigint not null default 0 check(reservation_revision>=0),
 account_byte_limit bigint check(account_byte_limit>0),
 global_byte_limit bigint check(global_byte_limit>0),
 check(not accepting_uploads or (account_byte_limit is not null and global_byte_limit is not null))
);
insert into community_private.media_budget_settings(singleton) values(true);
create table community_private.wallpaper_upload_reservations (
 actor_id uuid not null references public.profiles(id),request_id uuid not null,
 byte_size integer not null check(byte_size between 1 and 5242880),
 object_path text not null unique,created_at timestamptz not null default clock_timestamp(),
 primary key(actor_id,request_id),
 check(object_path=actor_id::text||'/'||request_id::text||'.jpg')
);
create table community_private.wallpaper_attachment_history (
 member_id uuid not null references public.profiles(id),version integer not null check(version>0),
 object_path text not null references community_private.wallpaper_upload_reservations(object_path),
 attached_at timestamptz not null default clock_timestamp(),primary key(member_id,version)
);
create index wallpaper_attachment_history_path on community_private.wallpaper_attachment_history(object_path);
create table community_private.wallpaper_upload_quarantines (
 object_path text primary key references community_private.wallpaper_upload_reservations(object_path),
 review_reference text not null check(length(btrim(review_reference)) between 1 and 2048 and review_reference!~'[[:cntrl:]]'),
 observed_storage_id uuid,observed_metadata jsonb,
 quarantined_at timestamptz not null default clock_timestamp(),
 check((observed_storage_id is null)=(observed_metadata is null))
);
create index wallpaper_upload_review_order on community_private.wallpaper_upload_reservations(created_at,object_path);
create index photo_upload_review_order on community_private.photo_upload_reservations(created_at,object_path);
do $$declare target text;begin
 foreach target in array array['media_budget_settings','wallpaper_upload_reservations','wallpaper_attachment_history','wallpaper_upload_quarantines'] loop
  execute format('alter table community_private.%I enable row level security',target);
  execute format('alter table community_private.%I force row level security',target);
  execute format('revoke all on community_private.%I from public,anon,authenticated,service_role',target);
  if target<>'media_budget_settings' then
   execute format('create trigger immutable_media_record before update or delete on community_private.%I for each row execute function community_private.immutable_audit()',target);
  end if;
 end loop;
end$$;

create function community_private.charge_wall_media_reservation() returns trigger
language plpgsql security definer set search_path=pg_catalog as $$
declare settings community_private.media_budget_settings%rowtype;account_bytes numeric;global_bytes numeric;
begin
 -- Both reservation APIs lock the actor first. This singleton serializes ALL
 -- accounts and both media types; totals are read after obtaining that lock.
 -- A real row update makes an older REPEATABLE READ snapshot fail safely too.
 update community_private.media_budget_settings set reservation_revision=reservation_revision+1
 where singleton returning * into settings;
 if not found or not settings.accepting_uploads or settings.account_byte_limit is null or settings.global_byte_limit is null then
  raise exception using errcode='55000',message='Wall media uploads are unavailable';end if;
 select coalesce(sum(byte_size) filter(where actor_id=new.actor_id),0),coalesce(sum(byte_size),0)
 into account_bytes,global_bytes from (
  select actor_id,byte_size from community_private.photo_upload_reservations
  union all select actor_id,byte_size from community_private.wallpaper_upload_reservations
 ) charged;
 if account_bytes+new.byte_size>settings.account_byte_limit or global_bytes+new.byte_size>settings.global_byte_limit then
  raise exception using errcode='54000',message='Wall media storage capacity reached';end if;
 return new;
end$$;
create trigger charge_wall_photo before insert on community_private.photo_upload_reservations
 for each row execute function community_private.charge_wall_media_reservation();
create trigger charge_wallpaper before insert on community_private.wallpaper_upload_reservations
 for each row execute function community_private.charge_wall_media_reservation();

create function public.reserve_wallpaper_upload(request_id uuid,byte_size integer,expected_version integer) returns text
language plpgsql security definer set search_path=pg_catalog as $$
declare actor uuid:=auth.uid();prior community_private.wallpaper_upload_reservations%rowtype;path text;
begin
 perform id from public.profiles where id=actor for update;
 if not found or not coalesce(public.is_active_app_user(actor),false) then raise exception using errcode='42501',message='Account unavailable';end if;
 if request_id is null or byte_size is null or byte_size not between 1 and 5242880 or expected_version is null or expected_version<0 then
  raise exception using errcode='22023',message='Invalid wallpaper reservation';end if;
 if expected_version<>coalesce((select version from community_private.wallpapers where member_id=actor),0) then
  raise exception using errcode='40001',message='Wallpaper changed; refresh first';end if;
 path:=actor::text||'/'||request_id::text||'.jpg';
 if exists(select from community_private.wallpaper_upload_quarantines where object_path=path) then
  raise exception using errcode='55000',message='Wallpaper upload is no longer available';end if;
 select * into prior from community_private.wallpaper_upload_reservations r where r.actor_id=actor and r.request_id=reserve_wallpaper_upload.request_id;
 if found then
  if prior.byte_size<>byte_size then raise exception using errcode='40001',message='Wallpaper reservation changed';end if;
  return prior.object_path;
 end if;
 insert into community_private.wallpaper_upload_reservations(actor_id,request_id,byte_size,object_path) values(actor,request_id,byte_size,path);
 return path;
end$$;

-- Storage must never acknowledge metadata claiming more bytes than were charged.
-- Late matching uploads are accepted even after quarantine: their evidence and
-- charge remain retained. This hook does not delete physical Storage bytes.
create function community_private.guard_wall_media_storage() returns trigger
language plpgsql security definer set search_path=pg_catalog as $$
declare expected_bytes integer;
begin
 if tg_op='UPDATE' and old.bucket_id in ('wall-post-photos','member-wallpapers') and
  (new.bucket_id is distinct from old.bucket_id or new.name is distinct from old.name or new.id is distinct from old.id) then
  raise exception using errcode='55000',message='Wall media object identity is immutable';end if;
 if new.bucket_id not in ('wall-post-photos','member-wallpapers') then return new;end if;
 if new.bucket_id='wall-post-photos' then
  select byte_size into expected_bytes from community_private.photo_upload_reservations where object_path=new.name;
 else
  select byte_size into expected_bytes from community_private.wallpaper_upload_reservations where object_path=new.name;
 end if;
 if expected_bytes is null or new.metadata->>'size' is distinct from expected_bytes::text or new.metadata->>'mimetype' is distinct from 'image/jpeg' then
  raise exception using errcode='22023',message='Exact reserved media evidence required';end if;
 return new;
end$$;
create trigger guard_wall_media_storage before insert or update on storage.objects
 for each row execute function community_private.guard_wall_media_storage();

create function community_private.guard_reserved_wallpaper() returns trigger
language plpgsql security definer set search_path=pg_catalog as $$
begin
 if new.object_path is null then return new;end if;
 -- set_my_wallpaper has already taken this lock. Taking it here also covers
 -- trusted direct writes, and serializes linkage against owner quarantine.
 perform id from public.profiles where id=new.member_id for update;
 if not exists(select from community_private.wallpaper_upload_reservations r where r.actor_id=new.member_id and r.object_path=new.object_path) then
  raise exception using errcode='42501',message='Reserved wallpaper required';end if;
 if exists(select from community_private.wallpaper_upload_quarantines where object_path=new.object_path) then
  raise exception using errcode='55000',message='Wallpaper upload is no longer available';end if;
 insert into community_private.wallpaper_attachment_history(member_id,version,object_path) values(new.member_id,new.version,new.object_path);
 return new;
end$$;
-- AFTER avoids double audit writes from INSERT ... ON CONFLICT DO UPDATE.
create trigger guard_reserved_wallpaper after insert or update on community_private.wallpapers
 for each row execute function community_private.guard_reserved_wallpaper();

revoke all on function community_private.charge_wall_media_reservation(),community_private.guard_wall_media_storage(),
 community_private.guard_reserved_wallpaper(),public.reserve_wallpaper_upload(uuid,integer,integer) from public,anon,authenticated,service_role;
grant execute on function public.reserve_wallpaper_upload(uuid,integer,integer) to authenticated;
commit;
