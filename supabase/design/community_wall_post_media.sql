-- LOCAL DESIGN ONLY. Provision the private bucket through Storage API before rollout.
begin;
do $$begin
 if not exists(select from storage.buckets where id='wall-post-photos' and not public
  and file_size_limit=4194304 and allowed_mime_types=array['image/jpeg']::text[]) then
  raise exception 'Private wall-post-photos JPEG bucket with 4 MiB limit required';end if;
 if exists(select from storage.objects where bucket_id='wall-post-photos') then raise exception 'New post-photo bucket must be empty';end if;
 if not (select relrowsecurity from pg_class where oid='storage.objects'::regclass) then raise exception 'Storage RLS required';end if;
end$$;
create function public.get_wall_photo_path(target_post uuid,photo_position integer) returns text
language sql stable security definer set search_path=pg_catalog as $$
 select i.object_path from community_private.post_images i where i.post_id=target_post
 and i.position=photo_position and community_private.can_read(target_post);
$$;
revoke all on function public.get_wall_photo_path(uuid,integer) from public,anon,authenticated,service_role;
grant execute on function public.get_wall_photo_path(uuid,integer) to authenticated;
create policy wall_photo_no_browser_read on storage.objects as restrictive for select to anon,authenticated using(bucket_id<>'wall-post-photos');
create policy wall_photo_no_browser_insert on storage.objects as restrictive for insert to anon,authenticated with check(bucket_id<>'wall-post-photos');
create policy wall_photo_no_browser_update on storage.objects as restrictive for update to anon,authenticated using(bucket_id<>'wall-post-photos') with check(bucket_id<>'wall-post-photos');
create policy wall_photo_no_browser_delete on storage.objects as restrictive for delete to anon,authenticated using(bucket_id<>'wall-post-photos');
commit;
