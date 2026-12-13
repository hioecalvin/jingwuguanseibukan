-- LOCAL CANDIDATE. Owner-only bounded reconciliation inventory, not deletion authority.
-- Missing Storage metadata is never interpreted as proof that physical bytes are absent.
begin;
create function community_private.inspect_wall_media(target_bucket text,after_path text default null,page_size integer default 50)
returns jsonb language plpgsql stable security definer set search_path=pg_catalog as $$
declare items jsonb;more boolean;last_item jsonb;
begin
 if target_bucket is null or target_bucket not in('member-wallpapers','wall-post-photos')
  or page_size is null or page_size not between 1 and 100
  or (after_path is not null and (length(after_path) not between 1 and 1024 or after_path~'[[:cntrl:]]')) then
  raise exception using errcode='22023',message='Bounded wall bucket inventory required';end if;
 -- Bound each indexed source before merging. Storage-only objects are included:
 -- reservations alone cannot reveal an unaccounted object from an old upload.
 with reserved as (
  (select object_path,byte_size from community_private.wallpaper_upload_reservations
   where target_bucket='member-wallpapers' and (after_path is null or object_path>after_path) order by object_path limit page_size+1)
  union all
  (select object_path,byte_size from community_private.photo_upload_reservations
   where target_bucket='wall-post-photos' and (after_path is null or object_path>after_path) order by object_path limit page_size+1)
 ), stored as (
  select o.name object_path,o.id,o.metadata from storage.objects o
  where o.bucket_id=target_bucket and (after_path is null or o.name>after_path)
  order by o.name limit page_size+1
 ), paths as (
  select object_path from reserved union select object_path from stored
 ), candidates as (
  select object_path from paths order by object_path limit page_size+1
 ), numbered as (
  select p.object_path,row_number() over(order by p.object_path) position,
   r.byte_size,s.id storage_id,s.metadata,
   case when target_bucket='member-wallpapers' then exists(select from community_private.wallpapers w where w.object_path=p.object_path)
    else exists(select from community_private.post_images i where i.object_path=p.object_path) end attached,
   case when target_bucket='member-wallpapers' then exists(select from community_private.wallpaper_attachment_history h where h.object_path=p.object_path)
    else exists(select from community_private.publication_requests h where h.payload->'photos' ? p.object_path) end previously_attached,
   case when target_bucket='member-wallpapers' then exists(select from community_private.wallpaper_upload_quarantines q where q.object_path=p.object_path)
    else exists(select from community_private.photo_upload_quarantines q where q.object_path=p.object_path) end quarantined
  from candidates p left join reserved r using(object_path) left join stored s using(object_path)
 )
 select coalesce(jsonb_agg(jsonb_build_object('object_path',object_path,'reserved_bytes',byte_size,'storage_id',storage_id,
  'metadata_present',storage_id is not null,'metadata_matches_reservation',coalesce(storage_id is not null and byte_size is not null and metadata->>'size'=byte_size::text and metadata->>'mimetype'='image/jpeg',false),
  'currently_attached',attached,'previously_attached',previously_attached,'quarantined',quarantined,
  'state',case when byte_size is null then 'unaccounted_metadata' when storage_id is null then 'metadata_missing_uncertain'
    when metadata->>'size' is distinct from byte_size::text or metadata->>'mimetype' is distinct from 'image/jpeg' then 'metadata_mismatch'
    when attached or previously_attached then 'retained_attachment' when quarantined then 'quarantined_retained' else 'unattached_review_required' end,
  'deletion_authorized',false,'quota_release_authorized',false)
  order by object_path) filter(where position<=page_size),'[]'::jsonb),count(*)>page_size into items,more from numbered;
 last_item:=items->(jsonb_array_length(items)-1);
 return jsonb_build_object('bucket',target_bucket,'items',items,'next_cursor',case when more then last_item->'object_path' end,
  'physical_bytes_verified',false,'snapshot_at',statement_timestamp());
end$$;
revoke all on function community_private.inspect_wall_media(text,text,integer) from public,anon,authenticated,service_role;
commit;
