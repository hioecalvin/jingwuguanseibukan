begin;
update community_private.media_budget_settings set accepting_uploads=true,account_byte_limit=1048576,global_byte_limit=2097152 where singleton;
select set_config('request.jwt.claim.sub',(select id::text from profiles where registration_number='0101'),true);
select set_config('test.wall.path',public.reserve_wallpaper_upload('fc040000-0000-4000-8000-000000000001',718,0),true);

-- The Storage authorization INSERT is rolled back before physical upload.
savepoint permission_probe;
insert into storage.objects(bucket_id,name,metadata) values('member-wallpapers',current_setting('test.wall.path'),'{"mimetype":"image/jpeg","contentLength":718}');
rollback to permission_probe;
release permission_probe;
savepoint old_permission_probe;
insert into storage.objects(bucket_id,name,metadata) values('member-wallpapers',current_setting('test.wall.path'),null);
rollback to old_permission_probe;
release old_permission_probe;

do $$begin
 begin
  insert into storage.objects(bucket_id,name,metadata) values('member-wallpapers',current_setting('test.wall.path'),'{"mimetype":"image/jpeg","contentLength":718}');
  set constraints storage.validate_wall_media_storage_commit immediate;
  raise exception 'Incomplete metadata could commit';
 exception when invalid_parameter_value then null;end;
 begin
  insert into storage.objects(bucket_id,name,metadata) values('member-wallpapers',current_setting('test.wall.path'),null);
  set constraints storage.validate_wall_media_storage_commit immediate;
  raise exception 'Null metadata could commit';
 exception when invalid_parameter_value then null;end;
 begin
  insert into storage.objects(bucket_id,name,metadata) values('member-wallpapers',current_setting('test.wall.path'),'{"mimetype":"image/jpeg","size":719}');
  raise exception 'Wrong size accepted';
 exception when invalid_parameter_value then null;end;
 begin
  insert into storage.objects(bucket_id,name,metadata) values('member-wallpapers',current_setting('test.wall.path'),'{"mimetype":"image/png","size":718}');
  raise exception 'Wrong type accepted';
 exception when invalid_parameter_value then null;end;
 begin
  insert into storage.objects(bucket_id,name,metadata) values('member-wallpapers','unreserved.jpg','{"mimetype":"image/jpeg","size":718}');
  raise exception 'Unreserved object accepted';
 exception when invalid_parameter_value then null;end;
end$$;
set constraints storage.validate_wall_media_storage_commit deferred;
-- A real completed object must pass the same commit constraint.
insert into storage.objects(bucket_id,name,metadata) values('member-wallpapers',current_setting('test.wall.path'),'{"mimetype":"image/jpeg","size":718}');
set constraints storage.validate_wall_media_storage_commit immediate;
set constraints storage.validate_wall_media_storage_commit deferred;
do $$begin
 begin
  update storage.objects set name='other.jpg' where bucket_id='member-wallpapers' and name=current_setting('test.wall.path');
  raise exception 'Object identity changed';
 exception when object_not_in_prerequisite_state then null;end;
 begin
  update storage.objects set metadata=null where bucket_id='member-wallpapers' and name=current_setting('test.wall.path');
  set constraints storage.validate_wall_media_storage_commit immediate;
  raise exception 'Final metadata removed';
 exception when invalid_parameter_value then null;end;
 if not exists(select from storage.objects where bucket_id='member-wallpapers' and name=current_setting('test.wall.path') and metadata->>'size'='718') then raise exception 'Original valid object changed';end if;
end$$;
set constraints storage.validate_wall_media_storage_commit deferred;
-- Multiple same-transaction events check final state, not intermediate tuples.
select set_config('test.wall.path2',public.reserve_wallpaper_upload('fc040000-0000-4000-8000-000000000002',718,0),true);
insert into storage.objects(bucket_id,name,metadata) values('member-wallpapers',current_setting('test.wall.path2'),'{"mimetype":"image/jpeg","contentLength":718}');
update storage.objects set metadata='{"mimetype":"image/jpeg","size":718}' where bucket_id='member-wallpapers' and name=current_setting('test.wall.path2');
set constraints storage.validate_wall_media_storage_commit immediate;
set constraints storage.validate_wall_media_storage_commit deferred;
select set_config('request.jwt.claim.sub',(select id::text from profiles where registration_number='0002'),true);
select set_config('test.photo.path',public.reserve_wall_photo_upload(
 'fc040000-0000-4000-8000-000000000003',repeat('a',64),718,
 (select jsonb_build_array(jsonb_build_object('classId',class_id,'dojoId',dojo_id)) from public.dojo_admin_assignments
  where user_id=auth.uid() and active order by class_id,dojo_id limit 1)),true);
savepoint photo_permission_probe;
insert into storage.objects(bucket_id,name,metadata) values('wall-post-photos',current_setting('test.photo.path'),'{"mimetype":"image/jpeg","contentLength":718}');
rollback to photo_permission_probe;
release photo_permission_probe;
insert into storage.objects(bucket_id,name,metadata) values('wall-post-photos',current_setting('test.photo.path'),'{"mimetype":"image/jpeg","size":718}');
set constraints storage.validate_wall_media_storage_commit immediate;
set local role authenticated;
do $$begin
 if exists(select from storage.objects where bucket_id in('member-wallpapers','wall-post-photos')) then raise exception 'Direct browser media read allowed';end if;
 begin
  insert into storage.objects(bucket_id,name,metadata) values('member-wallpapers',current_setting('test.wall.path'),'{"mimetype":"image/jpeg","size":718}');
  raise exception 'Browser direct write allowed';
 exception when insufficient_privilege then null;end;
end$$;
reset role;
do $$begin
 if has_function_privilege('authenticated','community_private.validate_wall_media_storage_commit()','EXECUTE')
  or has_function_privilege('service_role','community_private.validate_wall_media_storage_commit()','EXECUTE') then raise exception 'Direct validator execution granted';end if;
 if not exists(select from pg_trigger where tgrelid='storage.objects'::regclass and tgname='validate_wall_media_storage_commit' and tgdeferrable and tginitdeferred) then raise exception 'Missing commit validation';end if;
end$$;
select 'WALL_STORAGE_LIFECYCLE_ASSERTIONS_PASSED';
rollback;
