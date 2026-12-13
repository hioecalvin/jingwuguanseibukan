-- LOCAL CANDIDATE. Read-only selection for a future explicit appointment publisher.
-- Posting scope is chosen by an administrator; never infer enrollment/home dojo.
-- Audit recorded_at is not the original appointment date. No posts or messages.
begin;
create function public.get_wall_instructor_appointment_sources(selected_scopes jsonb,
 search_text text default '',after_id uuid default null,page_size integer default 25) returns jsonb
language plpgsql stable security definer set search_path=pg_catalog as $$
declare actor uuid:=auth.uid();items jsonb;more boolean;last_item jsonb;super_admin boolean;
begin
 -- Reuse the existing exact selected-scope and author authorization contract.
 -- This rejects the entire request even if an unauthorized scope has no results.
 -- The returned membership candidates are deliberately discarded: the subject
 -- is established by an immutable appointment occurrence, not membership.
 perform public.get_wall_tag_candidates(selected_scopes,search_text,after_id,page_size);
 super_admin:=coalesce(public.is_active_super_admin(actor),false);
 with selected_classes as (
  select distinct (s->>'classId')::uuid class_id from jsonb_array_elements(selected_scopes) s
 ), candidates as (
  select a.id,a.member_id,a.class_id,a.recorded_at,p.registration_number,p.full_name,c.name class_name,
   instructor_private.is_appointed(a.member_id,a.class_id) currently_appointed
  from instructor_private.audit a join selected_classes s on s.class_id=a.class_id
  join public.profiles p on p.id=a.member_id join public.classes c on c.id=a.class_id
  where a.new_active and not a.previous_active and (after_id is null or a.id>after_id)
   and (super_admin or (p.account_status::text='active' and p.date_of_passing is null))
   and (btrim(search_text)='' or strpos(lower(p.registration_number),lower(btrim(search_text)))>0
    or strpos(lower(p.full_name),lower(btrim(search_text)))>0)
  order by a.id limit page_size+1
 ), numbered as (select *,row_number() over(order by id) position from candidates)
 select coalesce(jsonb_agg(jsonb_build_object(
  'id',id,'memberId',member_id,'memberName',full_name,'jsId',registration_number,
  'classId',class_id,'className',class_name,'recordedAt',recorded_at,
  'originalDate',null,'requiresDateConfirmation',true,'currentlyAppointed',currently_appointed
 ) order by id) filter(where position<=page_size),'[]'::jsonb),count(*)>page_size into items,more from numbered;
 last_item:=items->(jsonb_array_length(items)-1);
 return jsonb_build_object('items',items,'nextCursor',case when more then last_item->'id' end);
end$$;
alter function public.get_wall_instructor_appointment_sources(jsonb,text,uuid,integer) owner to postgres;
revoke all on function public.get_wall_instructor_appointment_sources(jsonb,text,uuid,integer) from public,anon,authenticated,service_role;
grant execute on function public.get_wall_instructor_appointment_sources(jsonb,text,uuid,integer) to authenticated;
commit;
