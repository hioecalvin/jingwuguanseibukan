-- LOCAL DESIGN ONLY; apply after interaction, appearance and wallpaper designs.
begin;
create function public.get_member_wall_by_js_id(target_js_id text,before_date date default null,before_id uuid default null,page_size integer default 25)
returns jsonb language plpgsql stable security definer set search_path=pg_catalog as $$
declare person jsonb; member_record uuid; page jsonb; wallpaper jsonb;
begin
 if not coalesce(public.is_active_app_user(auth.uid()),false) then raise exception using errcode='42501',message='Sign in required';end if;
 person:=public.get_member_profile_by_js_id(target_js_id);
 if person is null then return null;end if;
 select p.id into strict member_record from public.profiles p where p.registration_number=person->>'member_id';
 page:=public.get_wall_page('member',member_record,before_date,before_id,page_size);
 if page is null then return null;end if;
 wallpaper:=public.get_member_wallpaper(person->>'member_id');
 return jsonb_build_object('member_id',person->>'member_id','name',person->>'full_name',
  'can_edit',member_record=auth.uid(),'appearance',public.get_member_wall_appearance(member_record),
  'wallpaper',jsonb_build_object('version',coalesce((wallpaper->>'version')::integer,0),'has_photo',coalesce((wallpaper->>'has_photo')::boolean,false)),
  'posts',page->'posts','next_cursor',page->'next_cursor');
end$$;
revoke all on function public.get_member_wall_by_js_id(text,date,uuid,integer) from public,anon,authenticated,service_role;
grant execute on function public.get_member_wall_by_js_id(text,date,uuid,integer) to authenticated;
commit;
