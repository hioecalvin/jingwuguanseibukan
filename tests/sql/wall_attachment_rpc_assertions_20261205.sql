begin;
update community_private.media_budget_settings set accepting_uploads=true,account_byte_limit=1048576,global_byte_limit=2097152 where singleton;
select set_config('request.jwt.claim.sub',(select id::text from public.profiles where registration_number='0101'),true);
select set_config('test.wall.path',public.reserve_wallpaper_upload('fc050000-0000-4000-8000-000000000001',718,0),true);
insert into storage.objects(bucket_id,name,metadata) values('member-wallpapers',current_setting('test.wall.path'),'{"mimetype":"image/jpeg","size":718}');
set constraints storage.validate_wall_media_storage_commit immediate;
set local role authenticated;
do $$declare result jsonb;begin
 result:=public.get_my_wallpaper();
 if result<>jsonb_build_object('version',0,'has_photo',false) then raise exception 'Unexpected starting state';end if;
 result:=public.set_my_wallpaper(current_setting('test.wall.path'),0);
 raise notice 'Attach return version=%, has_photo=%',result->'version',result->'has_photo';
 if result<>jsonb_build_object('version',1,'has_photo',true) then raise exception 'Attach return does not match persisted revision';end if;
 result:=public.get_member_wallpaper('0101');
 if result->>'object_path' is distinct from current_setting('test.wall.path') or result->>'version'<>'1' then raise exception 'Reader does not match attachment';end if;
 begin
  perform public.set_my_wallpaper(null,0);
  raise exception 'Stale version was accepted';
 exception when serialization_failure then null;end;
 result:=public.get_my_wallpaper();
 if result<>jsonb_build_object('version',1,'has_photo',true) then raise exception 'Stale request changed attachment';end if;
 result:=public.set_my_wallpaper(null,1);
 if result<>jsonb_build_object('version',2,'has_photo',false) then raise exception 'Detach return does not match persisted revision';end if;
 result:=public.get_member_wallpaper('0101');
 if result->>'object_path' is not null or result->>'version'<>'2' then raise exception 'Reader does not match detachment';end if;
end$$;
reset role;
select 'WALL_ATTACHMENT_RPC_ASSERTIONS_PASSED';
rollback;
