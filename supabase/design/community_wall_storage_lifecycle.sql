-- LOCAL FOLLOW-ON CANDIDATE. Preserve the frozen original wall package.
-- Storage performs a rolled-back permission INSERT before it knows final size.
-- Keep reservation/identity checks immediate; require full evidence at commit.
begin;
lock table storage.objects in share row exclusive mode;
do $$
begin
 if not exists(select from pg_trigger where tgrelid='storage.objects'::regclass
  and tgname='guard_wall_media_storage' and not tgisinternal) then
  raise exception 'Existing wall media reservation guard required';
 end if;
 if exists(select from storage.objects o where o.bucket_id in('member-wallpapers','wall-post-photos')
  and not exists(
   select from (
    select object_path,byte_size,'member-wallpapers'::text bucket from community_private.wallpaper_upload_reservations
    union all select object_path,byte_size,'wall-post-photos' from community_private.photo_upload_reservations
   )r where r.bucket=o.bucket_id and r.object_path=o.name
    and o.metadata->>'size'=r.byte_size::text and o.metadata->>'mimetype'='image/jpeg'
  )) then raise exception 'Existing wall media evidence must reconcile first';end if;
end$$;

create or replace function community_private.guard_wall_media_storage() returns trigger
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
 if expected_bytes is null
  or (new.metadata ? 'size' and new.metadata->>'size' is distinct from expected_bytes::text)
  or (new.metadata ? 'contentLength' and new.metadata->>'contentLength' is distinct from expected_bytes::text)
  or (new.metadata ? 'mimetype' and new.metadata->>'mimetype' is distinct from 'image/jpeg') then
  raise exception using errcode='22023',message='Exact reserved media evidence required';end if;
 return new;
end$$;

create function community_private.validate_wall_media_storage_commit() returns trigger
language plpgsql security definer set search_path=pg_catalog as $$
declare actual storage.objects%rowtype;expected_bytes integer;
begin
 -- Inspect final row state; several events may belong to the same transaction.
 select * into actual from storage.objects where id=new.id;
 if not found then return null;end if;
 if actual.bucket_id not in('wall-post-photos','member-wallpapers') then return null;end if;
 if actual.bucket_id='wall-post-photos' then
  select byte_size into expected_bytes from community_private.photo_upload_reservations where object_path=actual.name;
 else
  select byte_size into expected_bytes from community_private.wallpaper_upload_reservations where object_path=actual.name;
 end if;
 if expected_bytes is null or actual.metadata->>'size' is distinct from expected_bytes::text
  or actual.metadata->>'mimetype' is distinct from 'image/jpeg' then
  raise exception using errcode='22023',message='Exact reserved media evidence required at commit';end if;
 return null;
end$$;
create constraint trigger validate_wall_media_storage_commit
 after insert or update on storage.objects deferrable initially deferred
 for each row when(new.bucket_id in('wall-post-photos','member-wallpapers'))
 execute function community_private.validate_wall_media_storage_commit();
revoke all on function community_private.guard_wall_media_storage(),community_private.validate_wall_media_storage_commit()
 from public,anon,authenticated,service_role;
commit;
