-- One read-only timeline for either an enrolled class or a dojo wall.
-- No fanout, background publisher, persistent copy or write on page load.
create function public.get_wall_timeline(
 target_class uuid default null, target_dojo uuid default null,
 before_sort timestamp without time zone default null,
 before_kind text default null, before_id uuid default null, page_size integer default 25,
 filter_kind text default 'all'
) returns jsonb
language plpgsql stable security definer set search_path=pg_catalog as $$
declare items jsonb; more boolean; last_item jsonb; shared_group uuid; wall_name text;
 viewer uuid:=auth.uid(); super_user boolean; today date:=(now() at time zone 'Asia/Jakarta')::date;
begin
 if not coalesce(public.is_active_app_user(viewer),false) then
  raise exception using errcode='42501',message='Sign in required';
 end if;
 super_user:=coalesce(public.is_active_super_admin(viewer),false);
 if num_nonnulls(target_class,target_dojo)<>1 or page_size is null or page_size not between 1 and 50
  or filter_kind is null or filter_kind not in ('all','enrollment','past','updates')
  or num_nonnulls(before_sort,before_kind,before_id) not in(0,3)
  or (before_sort is not null and not isfinite(before_sort))
  or (before_kind is not null and before_kind not in('wall','announcement','event','enrollment')) then
  raise exception using errcode='22023',message='Invalid timeline page';
 end if;
 if target_class is not null then
  if not exists(select from public.class_memberships m where m.user_id=viewer and m.class_id=target_class
    and m.status::text in('active','inactive','break','break_1','break_2')) then
   raise exception using errcode='42501',message='Class enrollment required';
  end if;
 else
  if not exists(select from public.dojos where id=target_dojo) then return null;end if;
  select g.id,g.name into shared_group,wall_name from community_private.dojo_wall_group_members gm
   join community_private.dojo_wall_groups g on g.id=gm.group_id where gm.dojo_id=target_dojo;
 end if;
 with places as materialized (
  select d.id,d.name,d.class_id,
   (super_user or public.is_class_admin(d.class_id,d.id,viewer) or exists(
     select from public.class_memberships own where own.user_id=viewer and own.class_id=d.class_id
      and own.dojo_id=d.id and own.status::text in ('active','break','break_1','break_2'))) as allowed
  from public.dojos d where d.class_id=target_class or d.id=target_dojo or exists(
   select from community_private.dojo_wall_group_members gm where gm.group_id=shared_group and gm.dojo_id=d.id)
 ), arts as materialized (
  select c.id,c.name from public.classes c where c.id=target_class or exists(
   select from places d where d.class_id=c.id and d.allowed)
 ), candidates as (
  select 'wall'::text kind,p.announcement_id id,p.event_date+coalesce(p.event_time,time '00:00') sort_key,
   null::text title,null::text description,null::text location,null::text art,null::text state
  from community_private.posts p
  where filter_kind in ('all','updates') and not p.retracted and community_private.can_read(p.announcement_id)
   and exists(select from community_private.scopes s where s.post_id=p.announcement_id and
    (s.class_id=target_class or (target_dojo is not null and exists(select from places d where d.id=s.dojo_id and d.class_id=s.class_id))))
  union all
  select 'announcement',a.id,a.created_at at time zone 'Asia/Jakarta',a.title,a.message,null,null,null
  from public.announcements a
  where filter_kind in ('all','updates') and a.published and not exists(select from community_private.posts p where p.announcement_id=a.id)
   and (super_user or public.can_view_announcement(a.id,a.class_id))
   and exists(select from arts c where exists(select from public.announcement_recipient_classes r where r.announcement_id=a.id and r.class_id=c.id)
    or (a.class_id=c.id and not exists(select from public.announcement_recipient_classes r where r.announcement_id=a.id)))
  union all
  select 'event',e.id,e.starts_at at time zone 'Asia/Jakarta',e.title,e.description,e.location,c.name,
   case when coalesce(e.end_at,e.starts_at)<=now() then 'past' when e.starts_at>now() then 'upcoming' else 'ongoing' end
  from public.events e join arts c on c.id=e.class_id
  where (filter_kind='all' or (filter_kind='past' and coalesce(e.end_at,e.starts_at)<=now()))
   and isfinite(e.starts_at) and (super_user or exists(
    select from public.class_memberships m where m.user_id=viewer and m.class_id=e.class_id
     and m.status::text in('active','break','break_1','break_2')))
   -- Events are class-wide. A venue matching another registered dojo belongs there.
   and (target_dojo is null or not exists(
    select from public.dojos v where v.class_id=e.class_id and lower(btrim(v.name))=lower(btrim(e.location))
     and not exists(select from places d where d.id=v.id and d.allowed)))
  union all
  select 'enrollment',md5('myjs-class-join:'||m.id::text)::uuid,m.joined_date::timestamp,
   p.full_name,'Joined '||c.name||' at '||d.name||'.',null,c.name,null
  from public.class_memberships m join public.profiles p on p.id=m.user_id join arts c on c.id=m.class_id
  -- The first documented transfer identifies the original dojo. Do not move
  -- historical entries to a member's current dojo when they transfer.
  left join lateral (
   select h.from_dojo_id,h.effective_date from public.dojo_migration_history h
   where h.membership_id=m.id and h.approved_at is not null and h.approved_by is not null
   order by h.effective_date,h.approved_at,h.id limit 1
  ) origin on true
  join places d on d.id=coalesce(origin.from_dojo_id,m.dojo_id) and d.class_id=c.id and d.allowed
  where filter_kind in ('all','enrollment') and p.account_status='active' and p.date_of_passing is null
   and nullif(btrim(p.full_name),'') is not null and m.status::text in ('active','inactive','break','break_1','break_2')
   and isfinite(m.joined_date) and m.joined_date>date '0001-01-01' and m.joined_date<=today
   and (origin.effective_date is null or origin.effective_date>=m.joined_date)
   and not exists(select from community_private.welcome_links l where l.membership_id=m.id)
   and not exists(select from community_private.enrollment_links l where l.membership_id=m.id)
 ), page as (
  select * from candidates c where before_sort is null or
   (c.sort_key,c.kind collate "C",c.id)<(before_sort,before_kind collate "C",before_id)
  order by c.sort_key desc,c.kind collate "C" desc,c.id desc limit page_size+1
 ), numbered as (
  select p.*,row_number() over(order by p.sort_key desc,p.kind collate "C" desc,p.id desc) position from page p
 )
 select coalesce(jsonb_agg(jsonb_build_object('kind',kind,'id',id,'sort_key',sort_key)||
  case when kind='wall' then jsonb_build_object('post',public.get_wall_post(id))
  else jsonb_build_object('title',title,'description',description,'event_date',sort_key::date,
   'event_time',case when kind='event' then sort_key::time end,'location',location,'art',art,'state',state) end
  order by sort_key desc,kind collate "C" desc,id desc) filter(where position<=page_size),'[]'::jsonb),
  count(*)>page_size into items,more from numbered;
 last_item:=items->(jsonb_array_length(items)-1);
 return jsonb_build_object('wall_name',wall_name,'items',items,'next_cursor',case when more then
  jsonb_build_object('sort_key',last_item->'sort_key','kind',last_item->'kind','id',last_item->'id') end);
end$$;
revoke all on function public.get_wall_timeline(uuid,uuid,timestamp without time zone,text,uuid,integer,text) from public,anon,authenticated,service_role;
grant execute on function public.get_wall_timeline(uuid,uuid,timestamp without time zone,text,uuid,integer,text) to authenticated;
