-- LOCAL DESIGN ONLY. Private bucket must be created via Storage API before rollout.
-- No bucket is created by this script; no live migration is applied.
begin;
do $$begin
 if not exists(select from storage.buckets where id='member-wallpapers' and not public
   and file_size_limit=5242880 and allowed_mime_types=array['image/jpeg']::text[]) then
  raise exception 'Create a private member-wallpapers JPEG bucket first';end if;
 if exists(select from storage.objects where bucket_id='member-wallpapers') then raise exception 'New wallpaper bucket must be empty';end if;
 if not (select relrowsecurity from pg_class where oid='storage.objects'::regclass) then raise exception 'Storage RLS required';end if;
end$$;
create table community_private.wallpapers (
 member_id uuid primary key references public.profiles(id),
 object_path text unique,
 version integer not null check(version>0),
 updated_at timestamptz not null default clock_timestamp()
);
alter table community_private.wallpapers enable row level security;
alter table community_private.wallpapers force row level security;
revoke all on community_private.wallpapers from public,anon,authenticated,service_role;

create function public.get_my_wallpaper() returns jsonb
language plpgsql stable security definer set search_path=pg_catalog as $$
declare result jsonb;begin
 if not coalesce(public.is_active_app_user(auth.uid()),false) then raise exception using errcode='42501',message='Account unavailable';end if;
 select jsonb_build_object('version',w.version,'has_photo',w.object_path is not null) into result
 from community_private.wallpapers w where w.member_id=auth.uid();
 return coalesce(result,jsonb_build_object('version',0,'has_photo',false));
end$$;

create function public.get_member_wallpaper(target_js_id text) returns jsonb
language plpgsql stable security definer set search_path=pg_catalog as $$
declare member_profile jsonb;begin
 if not coalesce(public.is_active_app_user(auth.uid()),false) then return null;end if;
 member_profile:=public.get_member_profile_by_js_id(target_js_id);
 if member_profile is null then return null;end if;
 -- Use the canonical unique JS ID returned by the existing privacy reader.
 return (select jsonb_build_object('version',w.version,'object_path',w.object_path,'has_photo',w.object_path is not null)
 from community_private.wallpapers w join public.profiles p on p.id=w.member_id
 where p.registration_number=member_profile->>'member_id');
end$$;

create function public.set_my_wallpaper(object_path text,expected_version integer) returns jsonb
language plpgsql security definer set search_path=pg_catalog as $$
declare actor uuid:=auth.uid();existing community_private.wallpapers%rowtype;begin
 perform 1 from public.profiles where id=actor for update;
 if not found or not coalesce(public.is_active_app_user(actor),false) then raise exception using errcode='42501',message='Account unavailable';end if;
 select * into existing from community_private.wallpapers where member_id=actor for update;
 if expected_version is null or expected_version<>coalesce(existing.version,0) then raise exception using errcode='40001',message='Wallpaper changed; refresh first';end if;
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
revoke all on function public.get_my_wallpaper(),public.get_member_wallpaper(text),public.set_my_wallpaper(text,integer) from public,anon,authenticated,service_role;
grant execute on function public.get_my_wallpaper(),public.get_member_wallpaper(text),public.set_my_wallpaper(text,integer) to authenticated;
-- All browser byte access goes through the authenticated application route. Old,
-- orphaned and removed objects cannot be reached through permissive bucket policies.
create policy member_wallpaper_no_browser_read on storage.objects as restrictive for select to anon,authenticated using(bucket_id<>'member-wallpapers');
create policy member_wallpaper_no_browser_insert on storage.objects as restrictive for insert to anon,authenticated with check(bucket_id<>'member-wallpapers');
create policy member_wallpaper_no_browser_update on storage.objects as restrictive for update to anon,authenticated using(bucket_id<>'member-wallpapers') with check(bucket_id<>'member-wallpapers');
create policy member_wallpaper_no_browser_delete on storage.objects as restrictive for delete to anon,authenticated using(bucket_id<>'member-wallpapers');
commit;
