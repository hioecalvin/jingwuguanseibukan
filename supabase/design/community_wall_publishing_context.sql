-- LOCAL DESIGN ONLY. Apply after community_wall_publication.sql in synthetic tests.
-- No migration, mounted UI, hosted schema compatibility or rollout is implied.
begin;
create function public.get_wall_publishing_context() returns jsonb
language plpgsql stable security definer set search_path=pg_catalog as $$
declare actor uuid:=auth.uid();school_now timestamp:=statement_timestamp() at time zone 'Asia/Jakarta';choices jsonb;
begin
 if actor is null or not coalesce(public.is_active_app_user(actor),false) then
  raise exception using errcode='42501',message='Account unavailable';end if;
 select coalesce(jsonb_agg(jsonb_build_object('id',d.class_id::text||':'||d.id::text,
  'classId',d.class_id,'dojoId',d.id,'className',c.name,'dojoName',d.name)
  order by c.name,d.name,d.class_id,d.id),'[]'::jsonb) into choices
 from public.dojos d join public.classes c on c.id=d.class_id
 where coalesce(public.is_active_super_admin(actor),false) or exists(
  select from public.dojo_admin_assignments a where a.user_id=actor and a.active
   and a.class_id=d.class_id and a.dojo_id=d.id);
 -- Match the publication writer: inactive classes remain selectable for past events.
 -- Instructor/member enrollment never supplies publishing authority.
 return jsonb_build_object('canPublish',jsonb_array_length(choices)>0,'allowedScopes',choices,
  'schoolDate',school_now::date,'schoolTime',to_char(school_now,'HH24:MI'),'schoolTimezone','Asia/Jakarta');
end$$;

create function public.get_wall_tag_candidates(selected_scopes jsonb,search_text text default '',
 after_id uuid default null,page_size integer default 25) returns jsonb
language plpgsql stable security definer set search_path=pg_catalog as $$
declare actor uuid:=auth.uid();scope record;items jsonb;more boolean;last_item jsonb;needle text:=lower(btrim(search_text));
begin
 if actor is null or not coalesce(public.is_active_app_user(actor),false) then
  raise exception using errcode='42501',message='Account unavailable';end if;
 if not coalesce(public.is_active_super_admin(actor),false) and not exists(
  select from public.dojo_admin_assignments a where a.user_id=actor and a.active) then
  raise exception using errcode='42501',message='Assigned Dojo Admin or Super Admin required';end if;
 if selected_scopes is null or jsonb_typeof(selected_scopes)<>'array'
  or search_text is null or length(search_text)>100 or page_size is null or page_size not between 1 and 50 then
  raise exception using errcode='22023',message='Invalid tag candidate page';end if;
 if jsonb_array_length(selected_scopes) not between 1 and 20 then
  raise exception using errcode='22023',message='Select up to 20 dojos';end if;
 if exists(select from jsonb_array_elements(selected_scopes) s where jsonb_typeof(s)<>'object'
  or not(s ? 'classId' and s ? 'dojoId') or (s-'classId'-'dojoId')<>'{}'::jsonb
  or jsonb_typeof(s->'classId')<>'string' or jsonb_typeof(s->'dojoId')<>'string') then
  raise exception using errcode='22023',message='Invalid scope';end if;
 for scope in select distinct (s->>'classId')::uuid class_id,(s->>'dojoId')::uuid dojo_id
  from jsonb_array_elements(selected_scopes)s loop
  if not exists(select from public.dojos d where d.id=scope.dojo_id and d.class_id=scope.class_id) then
   raise exception using errcode='22023',message='Dojo does not belong to class';end if;
  -- Reject the whole request, including a selected scope with no matching search rows.
  if not coalesce(public.is_active_super_admin(actor),false) and not exists(
   select from public.dojo_admin_assignments a where a.user_id=actor and a.active
    and a.class_id=scope.class_id and a.dojo_id=scope.dojo_id) then
   raise exception using errcode='42501',message='Assigned Dojo Admin required for every selected dojo';end if;
 end loop;
 with selected as (
  select distinct (s->>'classId')::uuid class_id,(s->>'dojoId')::uuid dojo_id from jsonb_array_elements(selected_scopes)s
 ), candidates as (
  select p.id,p.registration_number,p.full_name from public.profiles p
  where (after_id is null or p.id>after_id)
   and (needle='' or strpos(lower(p.registration_number),needle)>0 or strpos(lower(p.full_name),needle)>0)
   and exists(select from public.class_memberships m join selected s on s.class_id=m.class_id and s.dojo_id=m.dojo_id where m.user_id=p.id)
  order by p.id limit page_size+1
 ), numbered as (select *,row_number() over(order by id) position from candidates)
 select coalesce(jsonb_agg(jsonb_build_object('recordId',n.id,'memberId',n.registration_number,'name',n.full_name,
  'scopeIds',(select jsonb_agg(x.scope_id order by x.scope_id) from (
   select distinct s.class_id::text||':'||s.dojo_id::text scope_id
   from public.class_memberships m join selected s on s.class_id=m.class_id and s.dojo_id=m.dojo_id where m.user_id=n.id)x))
  order by n.id) filter(where n.position<=page_size),'[]'::jsonb),count(*)>page_size into items,more from numbered n;
 -- Membership history, disabled and unclaimed permanent profiles are eligible tags,
 -- matching the writer. These minimal administrative choices do not expand profile access.
 last_item:=items->(jsonb_array_length(items)-1);
 return jsonb_build_object('candidates',items,'next_cursor',case when more then jsonb_build_object('recordId',last_item->'recordId') end);
end$$;
revoke all on function public.get_wall_publishing_context(),public.get_wall_tag_candidates(jsonb,text,uuid,integer)
 from public,anon,authenticated,service_role;
grant execute on function public.get_wall_publishing_context(),public.get_wall_tag_candidates(jsonb,text,uuid,integer) to authenticated;
commit;
