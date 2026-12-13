-- LOCAL DESIGN ONLY. Apply after community_wall_publication.sql; not a migration.
-- Caller identity and audience checks are the existing public readers' contracts.
begin;
create function public.get_community_home_feed(
 before_sort timestamp without time zone default null,
 before_id uuid default null,
 page_size integer default 25
) returns jsonb
language plpgsql stable security definer set search_path=pg_catalog as $$
declare items jsonb;more boolean;last_item jsonb;
begin
 if not coalesce(public.is_active_app_user(auth.uid()),false) then
  raise exception using errcode='42501',message='Sign in required';
 end if;
 if page_size is null or page_size not between 1 and 50
  or (before_sort is null)<>(before_id is null)
  or (before_sort is not null and not isfinite(before_sort)) then
  raise exception using errcode='22023',message='Invalid Home feed page';
 end if;
 with candidates as (
  select 'wall'::text kind,p.announcement_id id,
   p.event_date+coalesce(p.event_time,time '00:00') sort_key,
   null::text title,null::text description,null::timestamptz created_at
  from community_private.posts p
  where not p.historical and not p.retracted and community_private.can_read(p.announcement_id)
  union all
  select 'announcement'::text,a.id,a.created_at at time zone 'Asia/Jakarta',a.title,a.message,a.created_at
  from public.announcements a
  where a.published
   and not exists(select from community_private.posts p where p.announcement_id=a.id)
   and (coalesce(public.is_active_super_admin(auth.uid()),false) or public.can_view_announcement(a.id,a.class_id))
 ), page as (
  select c.* from candidates c
  where before_sort is null or (c.sort_key,c.id)<(before_sort,before_id)
  order by c.sort_key desc,c.id desc limit page_size+1
 ), numbered as (
  select p.*,row_number() over(order by p.sort_key desc,p.id desc) position from page p
 )
 select coalesce(jsonb_agg(
  case when kind='wall' then
   jsonb_build_object('kind',kind,'id',id,'sort_key',sort_key,'post',public.get_wall_post(id))
  else
   jsonb_build_object('kind',kind,'id',id,'sort_key',sort_key,'title',title,'description',description,'created_at',created_at)
  end order by sort_key desc,id desc) filter(where position<=page_size),'[]'::jsonb),
  count(*)>page_size into items,more from numbered;
 last_item:=items->(jsonb_array_length(items)-1);
 -- Midnight is only a sorting fallback: get_wall_post preserves unknown event_time.
 return jsonb_build_object('items',items,'next_cursor',case when more then
  jsonb_build_object('sort_key',last_item->'sort_key','id',last_item->'id') end);
end$$;
revoke all on function public.get_community_home_feed(timestamp without time zone,uuid,integer) from public,anon,authenticated,service_role;
grant execute on function public.get_community_home_feed(timestamp without time zone,uuid,integer) to authenticated;
commit;
