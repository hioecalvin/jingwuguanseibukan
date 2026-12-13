-- LOCAL DESIGN ONLY; requires community_wall_interactions.sql. No live migration.
begin;
create table community_private.appearances (
 member_id uuid primary key references public.profiles(id),
 theme text not null check(theme in ('ink','ocean','forest','plum')),
 background text not null check(background in ('plain','glow','dots','lines')),
 version integer not null check(version>0),
 updated_at timestamptz not null default clock_timestamp()
);
alter table community_private.appearances enable row level security;
alter table community_private.appearances force row level security;
revoke all on community_private.appearances from public,anon,authenticated,service_role;

create function public.get_member_wall_appearance(target_member uuid) returns jsonb
language plpgsql stable security definer set search_path=pg_catalog as $$
declare jsid text; result jsonb;
begin
 if not coalesce(public.is_active_app_user(auth.uid()),false) then return null;end if;
 select registration_number into jsid from public.profiles where id=target_member;
 if jsid is null or public.get_member_profile_by_js_id(jsid) is null then return null;end if;
 select jsonb_build_object('theme',a.theme,'background',a.background,'version',a.version)
 into result from community_private.appearances a where a.member_id=target_member;
 return coalesce(result,jsonb_build_object('theme','ink','background','plain','version',0));
end$$;

-- No target-member argument: even admins cannot change someone else's personal theme.
create function public.save_my_wall_appearance(chosen_theme text,chosen_background text,expected_version integer) returns jsonb
language plpgsql security definer set search_path=pg_catalog as $$
declare existing community_private.appearances%rowtype; actor uuid:=auth.uid();
begin
 -- Profile lock serializes first-save races and blocks concurrent account revocation.
 perform 1 from public.profiles where id=actor for update;
 if not found or not coalesce(public.is_active_app_user(actor),false) then
  raise exception using errcode='42501',message='Account unavailable';end if;
 if chosen_theme is null or chosen_theme not in ('ink','ocean','forest','plum')
  or chosen_background is null or chosen_background not in ('plain','glow','dots','lines')
  or expected_version is null or expected_version<0 then
  raise exception using errcode='22023',message='Choose an available wall appearance';end if;
 select * into existing from community_private.appearances where member_id=actor for update;
 if coalesce(existing.version,0)<>expected_version then
  raise exception using errcode='40001',message='Wall appearance changed; refresh first';end if;
 insert into community_private.appearances(member_id,theme,background,version)
 values(actor,chosen_theme,chosen_background,expected_version+1)
 on conflict(member_id) do update set theme=excluded.theme,background=excluded.background,
 version=excluded.version,updated_at=clock_timestamp();
 return jsonb_build_object('theme',chosen_theme,'background',chosen_background,'version',expected_version+1);
end$$;
revoke all on function public.get_member_wall_appearance(uuid),public.save_my_wall_appearance(text,text,integer) from public,anon,authenticated,service_role;
grant execute on function public.get_member_wall_appearance(uuid),public.save_my_wall_appearance(text,text,integer) to authenticated;
commit;
