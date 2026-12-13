-- LOCAL DESIGN ONLY. No hosted mapping or migration is applied here.
-- Chushin / Zhongxin may share a wall through reviewed, explicit dojo UUIDs.
-- Display names never grant access; class records, source history and posting
-- permissions remain independent. This does not establish an anniversary date.
begin;
create table community_private.dojo_wall_groups (
 id uuid primary key,
 name text not null check(length(btrim(name)) between 1 and 100)
);
create table community_private.dojo_wall_group_members (
 dojo_id uuid primary key references public.dojos(id),
 group_id uuid not null references community_private.dojo_wall_groups(id)
);
alter table community_private.dojo_wall_groups enable row level security;
alter table community_private.dojo_wall_groups force row level security;
alter table community_private.dojo_wall_group_members enable row level security;
alter table community_private.dojo_wall_group_members force row level security;
revoke all on community_private.dojo_wall_groups,community_private.dojo_wall_group_members from public,anon,authenticated,service_role;

create function public.get_dojo_wall_page(target_dojo uuid,before_date date default null,before_id uuid default null,page_size integer default 25) returns jsonb
language plpgsql stable security definer set search_path=pg_catalog as $$
declare shared_group uuid;wall_name text;items jsonb;more boolean;last_item jsonb;
begin
 if not coalesce(public.is_active_app_user(auth.uid()),false) then
  raise exception using errcode='42501',message='Sign in required';end if;
 if target_dojo is null or page_size is null or page_size not between 1 and 50
  or (before_date is null)<>(before_id is null) or (before_date is not null and not isfinite(before_date)) then
  raise exception using errcode='22023',message='Invalid dojo wall page';end if;
 if not exists(select from public.dojos where id=target_dojo) then return null;end if;
 select g.id,g.name into shared_group,wall_name
 from community_private.dojo_wall_group_members m join community_private.dojo_wall_groups g on g.id=m.group_id
 where m.dojo_id=target_dojo;
 with candidates as (
  select p.* from community_private.posts p
  where community_private.can_read(p.announcement_id)
   and (before_date is null or (p.event_date,p.announcement_id)<(before_date,before_id))
   and exists(select from community_private.scopes s where s.post_id=p.announcement_id
    and (s.dojo_id=target_dojo or (shared_group is not null and exists(
     select from community_private.dojo_wall_group_members m where m.group_id=shared_group and m.dojo_id=s.dojo_id))))
  order by p.event_date desc,p.announcement_id desc limit page_size+1
 ), numbered as (select *,row_number() over(order by event_date desc,announcement_id desc) position from candidates)
 select coalesce(jsonb_agg(public.get_wall_post(announcement_id) order by event_date desc,announcement_id desc)
  filter(where position<=page_size),'[]'::jsonb),count(*)>page_size into items,more from numbered;
 last_item:=items->(jsonb_array_length(items)-1);
 return jsonb_build_object('wall_name',wall_name,'posts',items,'next_cursor',case when more then
  jsonb_build_object('event_date',last_item->'event_date','id',last_item->'id') end);
end$$;
revoke all on function public.get_dojo_wall_page(uuid,date,uuid,integer) from public,anon,authenticated,service_role;
grant execute on function public.get_dojo_wall_page(uuid,date,uuid,integer) to authenticated;
commit;
