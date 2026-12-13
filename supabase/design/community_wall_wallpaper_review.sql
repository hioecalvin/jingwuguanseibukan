-- LOCAL DESIGN ONLY. Wallpaper inventory after community_wall_media_budgets; no deletion worker.
-- An inventory result is not permission to delete. Never infer missing bytes from
-- absent metadata or release uncertain reservations. Historical attachments stay.
begin;
create function community_private.review_wallpaper_uploads(created_before timestamptz,
 after_created timestamptz default null,after_path text default null,page_size integer default 50) returns jsonb
language plpgsql stable security definer set search_path=pg_catalog as $$
declare items jsonb;more boolean;last_item jsonb;
begin
 if created_before is null or not isfinite(created_before) or created_before>statement_timestamp()
  or page_size is null or page_size not between 1 and 100 or (after_created is null)<>(after_path is null)
  or (after_created is not null and not isfinite(after_created))
  or (after_path is not null and length(after_path)>160) then raise exception using errcode='22023',message='Valid bounded wallpaper review required';end if;
 with candidates as (
  select r.* from community_private.wallpaper_upload_reservations r
  where r.created_at<created_before and (after_created is null or (r.created_at,r.object_path)>(after_created,after_path))
   and not exists(select from community_private.wallpaper_attachment_history i where i.object_path=r.object_path)
   and not exists(select from community_private.wallpapers p where p.object_path=r.object_path)
  order by r.created_at,r.object_path limit page_size+1
 ), numbered as (select *,row_number() over(order by created_at,object_path) position from candidates)
 select coalesce(jsonb_agg(jsonb_build_object('object_path',r.object_path,'created_at',r.created_at,'reserved_bytes',r.byte_size,
  'currently_attached',exists(select from community_private.wallpapers p where p.object_path=r.object_path),
  'quarantined',exists(select from community_private.wallpaper_upload_quarantines q where q.object_path=r.object_path),
  'storage',(select coalesce(jsonb_agg(jsonb_build_object('id',o.id,'metadata',o.metadata) order by o.id),'[]'::jsonb)
    from storage.objects o where o.bucket_id='member-wallpapers' and o.name=r.object_path)
 ) order by r.created_at,r.object_path) filter(where r.position<=page_size),'[]'::jsonb),count(*)>page_size into items,more from numbered r;
 last_item:=items->(jsonb_array_length(items)-1);
 return jsonb_build_object('items',items,'next_cursor',case when more then jsonb_build_object('created_at',last_item->'created_at','object_path',last_item->'object_path') end);
end$$;

create function community_private.quarantine_wallpaper(target_path text,created_before timestamptz,
 expected_storage_id uuid,expected_metadata jsonb,review_reference text) returns boolean
language plpgsql security definer set search_path=pg_catalog as $$
declare r community_private.wallpaper_upload_reservations%rowtype;o storage.objects%rowtype;object_count integer;
begin
 if target_path is null or length(target_path)>160 or created_before is null or not isfinite(created_before) or created_before>statement_timestamp()
  or review_reference is null or length(btrim(review_reference)) not between 1 and 2048 or review_reference~'[[:cntrl:]]'
  or (expected_storage_id is null)<>(expected_metadata is null) then raise exception using errcode='22023',message='Exact wallpaper review required';end if;
 select * into r from community_private.wallpaper_upload_reservations where object_path=target_path;
 if not found or r.created_at>=created_before then raise exception using errcode='22023',message='Reviewed reservation unavailable';end if;
 -- Same lock as reservation and publication. A publisher that has already won
 -- must finish before the attachment test; a later publisher sees the marker.
 perform id from public.profiles where id=r.actor_id for update;
 if exists(select from community_private.wallpaper_attachment_history where object_path=target_path)
  or exists(select from community_private.wallpapers p where p.object_path=target_path) then
  raise exception using errcode='55000',message='Previously attached wallpaper must be retained';end if;
 if exists(select from community_private.wallpaper_upload_quarantines where object_path=target_path) then return false;end if;
 select count(*) into object_count from storage.objects where bucket_id='member-wallpapers' and name=target_path;
 if object_count>1 then raise exception using errcode='40001',message='Storage identity changed';end if;
 select * into o from storage.objects where bucket_id='member-wallpapers' and name=target_path for share;
 if o.id is distinct from expected_storage_id or o.metadata is distinct from expected_metadata
  or (o.id is not null and (o.metadata->>'mimetype' is distinct from 'image/jpeg' or o.metadata->>'size' is distinct from r.byte_size::text)) then
  raise exception using errcode='40001',message='Storage evidence changed';end if;
 insert into community_private.wallpaper_upload_quarantines(object_path,review_reference,observed_storage_id,observed_metadata)
 values(target_path,btrim(review_reference),o.id,o.metadata);
 return true;
end$$;
revoke all on function community_private.review_wallpaper_uploads(timestamptz,timestamptz,text,integer),
 community_private.quarantine_wallpaper(text,timestamptz,uuid,jsonb,text) from public,anon,authenticated,service_role;
commit;
