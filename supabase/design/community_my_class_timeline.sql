-- LOCAL DESIGN ONLY: separate follow-on to the frozen 34-file wall package.
-- Read-only personal class navigation. Does not publish, enroll, or change access.
begin;
create function public.get_my_enrolled_classes() returns jsonb
language plpgsql stable security definer set search_path=pg_catalog as $$
declare result jsonb;
begin
 if not coalesce(public.is_active_app_user(auth.uid()),false) then
  raise exception using errcode='42501',message='Sign in required';
 end if;
 select coalesce(jsonb_agg(jsonb_build_object('id',c.id,'name',c.name,'dojos',(
  select coalesce(jsonb_agg(jsonb_build_object('id',e.dojo_id,'name',e.dojo_name,'status',e.status)
   order by e.dojo_name nulls last,e.dojo_id,e.status),'[]'::jsonb)
  from (select distinct m.dojo_id,d.name dojo_name,m.status::text status
   from public.class_memberships m left join public.dojos d on d.id=m.dojo_id
   where m.user_id=auth.uid() and m.class_id=c.id and m.dojo_id is not null and m.status::text in('active','inactive','break','break_1','break_2'))e
 )) order by c.name,c.id),'[]'::jsonb) into result
 from public.classes c where exists(select from public.class_memberships m
  where m.user_id=auth.uid() and m.class_id=c.id and m.status::text in('active','inactive','break','break_1','break_2'));
 return jsonb_build_object('classes',result);
end$$;

create function public.get_my_class_timeline(
 target_class uuid,
 before_sort timestamp without time zone default null,
 before_kind text default null,
 before_id uuid default null,
 page_size integer default 25
) returns jsonb
language plpgsql stable security definer set search_path=pg_catalog as $$
declare items jsonb;more boolean;last_item jsonb;
begin
 if not coalesce(public.is_active_app_user(auth.uid()),false) then
  raise exception using errcode='42501',message='Sign in required';
 end if;
 if target_class is null or page_size is null or page_size not between 1 and 50
  or num_nonnulls(before_sort,before_kind,before_id) not in(0,3)
  or (before_sort is not null and not isfinite(before_sort))
  or (before_kind is not null and before_kind not in('wall','announcement','event')) then
  raise exception using errcode='22023',message='Invalid class timeline page';
 end if;
 -- Even Super Admin's personal myClass view is limited to their own enrollments.
 if not exists(select from public.class_memberships m where m.user_id=auth.uid()
  and m.class_id=target_class and m.status::text in('active','inactive','break','break_1','break_2')) then
  raise exception using errcode='42501',message='Class enrollment required';
 end if;
 with candidates as (
  select 'wall'::text kind,p.announcement_id id,
   p.event_date+coalesce(p.event_time,time '00:00') sort_key,
   null::text title,null::text description,null::timestamptz created_at,
   null::timestamptz starts_at,null::timestamptz end_at,null::text location
  from community_private.posts p
  where not p.retracted and community_private.can_read(p.announcement_id)
   and exists(select from community_private.scopes s where s.post_id=p.announcement_id and s.class_id=target_class)
  -- EXISTS avoids repeating one shared post for its multiple dojo scopes.
  -- Historical posts intentionally remain in this class timeline.
  union all
  select 'announcement',a.id,a.created_at at time zone 'Asia/Jakarta',a.title,a.message,a.created_at,null,null,null
  from public.announcements a
  where a.published and not exists(select from community_private.posts p where p.announcement_id=a.id)
   and (coalesce(public.is_active_super_admin(auth.uid()),false) or public.can_view_announcement(a.id,a.class_id))
   and (exists(select from public.announcement_recipient_classes r where r.announcement_id=a.id and r.class_id=target_class)
    or (a.class_id=target_class and not exists(select from public.announcement_recipient_classes r where r.announcement_id=a.id)))
  union all
  select 'event',e.id,e.starts_at at time zone 'Asia/Jakarta',e.title,e.description,null,e.starts_at,e.end_at,e.location
  from public.events e where e.class_id=target_class
   -- Mirrors the existing events SELECT policy (040), with the active-caller guard above.
   and (coalesce(public.is_active_super_admin(auth.uid()),false) or exists(
    select from public.class_memberships m where m.user_id=auth.uid() and m.class_id=e.class_id
     and m.status::text in('active','break','break_1','break_2')))
 ), page as (
  select c.* from candidates c where before_sort is null or
   (c.sort_key,c.kind collate "C",c.id)<(before_sort,before_kind collate "C",before_id)
  order by c.sort_key desc,c.kind collate "C" desc,c.id desc limit page_size+1
 ), numbered as (
  select p.*,row_number() over(order by p.sort_key desc,p.kind collate "C" desc,p.id desc) position from page p
 )
 select coalesce(jsonb_agg(case kind
  when 'wall' then jsonb_build_object('kind',kind,'id',id,'sort_key',sort_key,'post',public.get_wall_post(id))
  when 'event' then jsonb_build_object('kind',kind,'id',id,'sort_key',sort_key,'title',title,'description',description,
   'starts_at',starts_at,'end_at',end_at,'event_date',(starts_at at time zone 'Asia/Jakarta')::date,
   'event_time',(starts_at at time zone 'Asia/Jakarta')::time,'location',location)
  else jsonb_build_object('kind',kind,'id',id,'sort_key',sort_key,'title',title,'description',description,'created_at',created_at)
  end order by sort_key desc,kind collate "C" desc,id desc) filter(where position<=page_size),'[]'::jsonb),
  count(*)>page_size into items,more from numbered;
 last_item:=items->(jsonb_array_length(items)-1);
 return jsonb_build_object('items',items,'next_cursor',case when more then
  jsonb_build_object('sort_key',last_item->'sort_key','kind',last_item->'kind','id',last_item->'id') end);
end$$;
revoke all on function public.get_my_enrolled_classes() from public,anon,authenticated,service_role;
revoke all on function public.get_my_class_timeline(uuid,timestamp without time zone,text,uuid,integer) from public,anon,authenticated,service_role;
grant execute on function public.get_my_enrolled_classes() to authenticated;
grant execute on function public.get_my_class_timeline(uuid,timestamp without time zone,text,uuid,integer) to authenticated;
commit;
