-- LOCAL DESIGN ONLY. No seeded dates, public endpoint, publication or scheduler.
-- A reviewed source UUID represents one dojo history; its explicit scopes refer
-- to existing class-specific dojo UUIDs. Names/group labels never establish identity.
begin;
create table community_private.dojo_establishment_sources (
 source_id uuid primary key,
 established_date date not null check(isfinite(established_date) and established_date>=date '0001-01-01'),
 evidence_reference text not null check(length(btrim(evidence_reference)) between 1 and 2048 and evidence_reference!~'[[:cntrl:]]'),
 scope_snapshot jsonb not null check(jsonb_typeof(scope_snapshot)='array' and jsonb_array_length(scope_snapshot) between 1 and 100),
 version integer not null check(version>0),
 verified_at timestamptz not null default clock_timestamp()
);
create table community_private.dojo_establishment_source_audit (
 id uuid primary key default gen_random_uuid(),
 source_id uuid not null references community_private.dojo_establishment_sources(source_id),
 established_date date not null,evidence_reference text not null,scope_snapshot jsonb not null,
 version integer not null check(version>0),recorded_at timestamptz not null default clock_timestamp(),
 unique(source_id,version)
);
alter table community_private.dojo_establishment_sources enable row level security;
alter table community_private.dojo_establishment_sources force row level security;
alter table community_private.dojo_establishment_source_audit enable row level security;
alter table community_private.dojo_establishment_source_audit force row level security;
revoke all on community_private.dojo_establishment_sources,community_private.dojo_establishment_source_audit from public,anon,authenticated,service_role;
create trigger community_dojo_establishment_audit_immutable before update or delete on community_private.dojo_establishment_source_audit
for each row execute function community_private.immutable_audit();

-- Owner-only evidence projection. Missing rows/blank names return no usable source;
-- invalid/duplicate requested IDs are rejected instead of silently deduplicated.
create function community_private.dojo_establishment_scope_snapshot(target_dojos uuid[]) returns jsonb
language plpgsql stable security definer set search_path=pg_catalog as $$
declare snapshot jsonb;
begin
 if target_dojos is null or cardinality(target_dojos) not between 1 and 100
  or array_position(target_dojos,null) is not null
  or (select count(distinct id) from unnest(target_dojos) id)<>cardinality(target_dojos) then
  raise exception using errcode='22023',message='One to one hundred distinct dojo IDs required';end if;
 select jsonb_agg(jsonb_build_object('dojo_id',d.id,'class_id',c.id,'dojo_name',d.name,'class_name',c.name,
  'dojo_active',d.active,'class_active',c.is_active) order by d.id) into snapshot
 from public.dojos d join public.classes c on c.id=d.class_id where d.id=any(target_dojos)
  and nullif(btrim(d.name),'') is not null and nullif(btrim(c.name),'') is not null;
 if snapshot is null or jsonb_array_length(snapshot)<>cardinality(target_dojos) then return null;end if;
 return snapshot;
end$$;

-- Compare-and-set reviewed evidence only. Private owner maintenance serializes
-- source setup so two source UUIDs cannot claim the same underlying dojo record.
create function community_private.verify_dojo_establishment_source(target_source uuid,target_dojos uuid[],
 original_date date,evidence_reference text,expected_version integer,reviewed_scopes jsonb) returns integer
language plpgsql security definer set search_path=pg_catalog as $$
declare previous community_private.dojo_establishment_sources%rowtype;snapshot jsonb;
 clean_reference text:=btrim(evidence_reference);today date:=(clock_timestamp() at time zone 'Asia/Jakarta')::date;
begin
 if target_source is null or original_date is null or not isfinite(original_date)
  or original_date<date '0001-01-01' or original_date>today or expected_version is null or expected_version<0
  or clean_reference is null or length(clean_reference) not between 1 and 2048 or clean_reference~'[[:cntrl:]]'
  or reviewed_scopes is null then raise exception using errcode='22023',message='Valid original date, evidence reference, source, version and reviewed scopes required';end if;
 -- Freeze the exact catalog membership/name/activity snapshot during review.
 lock table public.classes,public.dojos in share mode;
 lock table community_private.dojo_establishment_sources in share row exclusive mode;
 snapshot:=community_private.dojo_establishment_scope_snapshot(target_dojos);
 if snapshot is null or snapshot is distinct from reviewed_scopes then
  raise exception using errcode='22023',message='Exact current dojo scope review required';end if;
 select * into previous from community_private.dojo_establishment_sources where source_id=target_source for update;
 if coalesce(previous.version,0)<>expected_version then raise exception using errcode='40001',message='Dojo establishment source changed';end if;
 if exists(select from community_private.dojo_establishment_sources s
  cross join lateral jsonb_array_elements(s.scope_snapshot) scope
  where s.source_id<>target_source and (scope->>'dojo_id')::uuid=any(target_dojos)) then
  raise exception using errcode='23505',message='Dojo already belongs to a reviewed establishment source';end if;
 if previous.established_date=original_date and previous.evidence_reference=clean_reference and previous.scope_snapshot=snapshot then
  return previous.version;end if;
 insert into community_private.dojo_establishment_sources(source_id,established_date,evidence_reference,scope_snapshot,version)
 values(target_source,original_date,clean_reference,snapshot,expected_version+1)
 on conflict(source_id) do update set established_date=excluded.established_date,evidence_reference=excluded.evidence_reference,
  scope_snapshot=excluded.scope_snapshot,version=excluded.version,verified_at=clock_timestamp();
 insert into community_private.dojo_establishment_source_audit(source_id,established_date,evidence_reference,scope_snapshot,version)
 values(target_source,original_date,clean_reference,snapshot,expected_version+1);
 return expected_version+1;
end$$;

-- Read-only provenance result, not eligibility or publication. Inactive scopes can
-- be recorded honestly; a future publisher must additionally require active scopes.
-- Catalog changes suspend this result until the exact updated snapshot is reviewed.
create function community_private.verified_dojo_establishment_date(target_source uuid) returns date
language sql stable security definer set search_path=pg_catalog as $$
 select s.established_date from community_private.dojo_establishment_sources s
 where s.source_id=target_source and s.scope_snapshot=community_private.dojo_establishment_scope_snapshot(
  array(select (scope->>'dojo_id')::uuid from jsonb_array_elements(s.scope_snapshot) scope order by scope->>'dojo_id'));
$$;
revoke all on function community_private.dojo_establishment_scope_snapshot(uuid[]),
 community_private.verify_dojo_establishment_source(uuid,uuid[],date,text,integer,jsonb),
 community_private.verified_dojo_establishment_date(uuid) from public,anon,authenticated,service_role;
commit;
