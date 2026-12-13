-- LOCAL REVIEW DRAFT. Companion to dojo sources; no dates seeded or messages sent.
begin;
create table community_private.dojo_establishment_actor_audit (
 source_id uuid not null, version integer not null, actor_id uuid not null references public.profiles(id),
 recorded_at timestamptz not null default clock_timestamp(), primary key(source_id,version),
 foreign key(source_id,version) references community_private.dojo_establishment_source_audit(source_id,version)
);
alter table community_private.dojo_establishment_actor_audit enable row level security;
alter table community_private.dojo_establishment_actor_audit force row level security;
revoke all on community_private.dojo_establishment_actor_audit from public,anon,authenticated,service_role;
create trigger community_dojo_establishment_actor_immutable before update or delete on community_private.dojo_establishment_actor_audit
for each row execute function community_private.immutable_audit();

create function public.get_dojo_anniversary_details(target_dojos uuid[]) returns jsonb
language plpgsql stable security definer set search_path=pg_catalog as $$
declare snapshot jsonb; source community_private.dojo_establishment_sources%rowtype; matches integer;
begin
 if not coalesce(public.is_active_super_admin(auth.uid()),false) then raise exception using errcode='42501',message='Super Admin access required';end if;
 snapshot:=community_private.dojo_establishment_scope_snapshot(target_dojos);
 if snapshot is null then raise exception using errcode='22023',message='Dojo scope unavailable';end if;
 select count(*) into matches from community_private.dojo_establishment_sources s where exists(
  select from jsonb_array_elements(s.scope_snapshot) scope where (scope->>'dojo_id')::uuid=any(target_dojos));
 if matches>1 then raise exception using errcode='40001',message='These dojos have separate establishment records';end if;
 select * into source from community_private.dojo_establishment_sources s where exists(
  select from jsonb_array_elements(s.scope_snapshot) scope where (scope->>'dojo_id')::uuid=any(target_dojos));
 if source.source_id is not null and
  (select array_agg((scope->>'dojo_id')::uuid order by (scope->>'dojo_id')::uuid) from jsonb_array_elements(source.scope_snapshot) scope)
  is distinct from (select array_agg(id order by id) from unnest(target_dojos) id) then
  raise exception using errcode='40001',message='Review the complete establishment scope before editing';end if;
 return jsonb_build_object('source_id',source.source_id,'established_date',source.established_date,
  'evidence_reference',source.evidence_reference,'version',coalesce(source.version,0),'scopes',snapshot);
end$$;

create function public.save_dojo_anniversary_details(target_dojos uuid[], expected_source_id uuid,
 expected_version integer, reviewed_scopes jsonb, original_date date, evidence_reference text) returns jsonb
language plpgsql security definer set search_path=pg_catalog as $$
declare actor uuid:=auth.uid(); current_source jsonb; source_id uuid; next_version integer;
begin
 if not coalesce(public.is_active_super_admin(actor),false) then raise exception using errcode='42501',message='Super Admin access required';end if;
 perform 1 from public.profiles where id=actor for share;
 if not coalesce(public.is_active_super_admin(actor),false) then raise exception using errcode='42501',message='Super Admin access required';end if;
 lock table public.classes,public.dojos in share mode;
 lock table community_private.dojo_establishment_sources in share row exclusive mode;
 current_source:=public.get_dojo_anniversary_details(target_dojos);
 if expected_version is null or (current_source->>'version')::integer<>expected_version
  or (current_source->>'source_id')::uuid is distinct from expected_source_id then
  raise exception using errcode='40001',message='The establishment record changed; reload before saving';end if;
 source_id:=coalesce(expected_source_id,gen_random_uuid());
 next_version:=community_private.verify_dojo_establishment_source(source_id,target_dojos,original_date,evidence_reference,expected_version,reviewed_scopes);
 if next_version<>expected_version then
  insert into community_private.dojo_establishment_actor_audit(source_id,version,actor_id) values(source_id,next_version,actor);
 end if;
 return public.get_dojo_anniversary_details(target_dojos);
end$$;
revoke all on function public.get_dojo_anniversary_details(uuid[]),
 public.save_dojo_anniversary_details(uuid[],uuid,integer,jsonb,date,text) from public,anon,authenticated,service_role;
grant execute on function public.get_dojo_anniversary_details(uuid[]),
 public.save_dojo_anniversary_details(uuid[],uuid,integer,jsonb,date,text) to authenticated;
commit;
