-- LOCAL DESIGN ONLY. Requires the immutable imported-date evidence from 072.
-- No browser endpoint, scheduled job, publication, notification or historical backfill.
begin;
create table community_private.original_join_sources (
 member_id uuid primary key references public.profiles(id),
 original_joined_date date not null check(isfinite(original_joined_date)),
 evidence jsonb not null,
 version integer not null check(version>0),
 verified_at timestamptz not null default clock_timestamp()
);
create table community_private.original_join_source_audit (
 id uuid primary key default gen_random_uuid(),member_id uuid not null references public.profiles(id),
 version integer not null,original_joined_date date not null,evidence jsonb not null,
 recorded_at timestamptz not null default clock_timestamp(),unique(member_id,version)
);
alter table community_private.original_join_sources enable row level security;
alter table community_private.original_join_sources force row level security;
alter table community_private.original_join_source_audit enable row level security;
alter table community_private.original_join_source_audit force row level security;
revoke all on community_private.original_join_sources,community_private.original_join_source_audit from public,anon,authenticated,service_role;
create trigger community_original_join_audit_immutable before update or delete on community_private.original_join_source_audit
for each row execute function community_private.immutable_audit();

create function community_private.original_join_evidence(target_member uuid) returns jsonb
language plpgsql stable security definer set search_path=pg_catalog as $$
declare jsid text;joined date;evidence jsonb;today date:=(current_timestamp at time zone 'Asia/Jakarta')::date;
begin
 select p.registration_number into jsid from public.profiles p where p.id=target_member;
 if nullif(btrim(jsid),'') is null then return null;end if;
 -- No fuzzy name/number matching, no oldest-current-membership substitution.
 -- All source rows for this member must agree, even across imported workbooks.
 if exists(select from member_import_private.membership_joined_date_updates e
  join public.class_memberships m on m.id=e.membership_id where m.user_id=target_member
   and (regexp_replace(lower(e.member_id_snapshot),'[-[:space:]]','','g')<>regexp_replace(lower(jsid),'[-[:space:]]','','g')
    or nullif(btrim(e.source_filename),'') is null or not isfinite(e.new_joined_date)
    or e.new_joined_date<date '0001-01-01' or e.new_joined_date>today)) then return null;end if;
 select min(e.new_joined_date) into joined
 from member_import_private.membership_joined_date_updates e join public.class_memberships m on m.id=e.membership_id
 where m.user_id=target_member having count(distinct e.new_joined_date)=1;
 if joined is null then return null;end if;
 select jsonb_agg(jsonb_build_object('source_sha256',e.source_sha256,'source_filename',e.source_filename,
  'source_row',e.source_row,'membership_id',e.membership_id,'member_id_snapshot',e.member_id_snapshot,
  'joined_date',e.new_joined_date) order by e.source_sha256,e.membership_id) into evidence
 from member_import_private.membership_joined_date_updates e join public.class_memberships m on m.id=e.membership_id where m.user_id=target_member;
 return jsonb_build_object('member_id',target_member,'joined_date',joined,'sources',evidence);
end$$;

-- Compare-and-set pins exactly the evidence reviewed by an owner. Conflicts do not
-- replace prior records; the reader below immediately suspends stale evidence.
create function community_private.verify_original_join_source(target_member uuid,expected_version integer,reviewed_evidence jsonb) returns integer
language plpgsql security definer set search_path=pg_catalog as $$
declare evidence jsonb;previous community_private.original_join_sources%rowtype;
begin
 if target_member is null or expected_version is null or expected_version<0 or reviewed_evidence is null then
  raise exception using errcode='22023',message='Member, version and reviewed evidence required';end if;
 -- The import evidence is immutable, but prevent concurrent inserts while pinning
 -- the complete source set. Owner-only offline operation, never a daily-job lock.
 lock table member_import_private.membership_joined_date_updates in share mode;
 perform 1 from public.profiles where id=target_member for update;
 if not found then raise exception using errcode='22023',message='Member not available';end if;
 perform m.id from public.class_memberships m where m.user_id=target_member order by m.id for share;
 select * into previous from community_private.original_join_sources where member_id=target_member for update;
 if coalesce(previous.version,0)<>expected_version then raise exception using errcode='40001',message='Original join evidence changed';end if;
 evidence:=community_private.original_join_evidence(target_member);
 if evidence is null or evidence is distinct from reviewed_evidence then
  raise exception using errcode='22023',message='Consistent reviewed original joining-date evidence required';end if;
 if previous.evidence=evidence then return previous.version;end if;
 insert into community_private.original_join_sources(member_id,original_joined_date,evidence,version)
 values(target_member,(evidence->>'joined_date')::date,evidence,expected_version+1)
 on conflict(member_id) do update set original_joined_date=excluded.original_joined_date,evidence=excluded.evidence,
  version=excluded.version,verified_at=clock_timestamp();
 insert into community_private.original_join_source_audit(member_id,version,original_joined_date,evidence)
 values(target_member,expected_version+1,(evidence->>'joined_date')::date,evidence);
 return expected_version+1;
end$$;

create function community_private.verified_original_join_date(target_member uuid) returns date
language sql stable security definer set search_path=pg_catalog as $$
 select s.original_joined_date from community_private.original_join_sources s
 where s.member_id=target_member and s.evidence=community_private.original_join_evidence(target_member);
$$;

-- Read-only, owner-only planning input for a future daily processor. Uses server
-- Jakarta today, with no user-supplied date, DOB, guardian flag or publication data.
create function community_private.due_member_celebrations(after_member uuid default null,page_size integer default 50) returns jsonb
language plpgsql stable security definer set search_path=pg_catalog as $$
declare today date:=(current_timestamp at time zone 'Asia/Jakarta')::date;members jsonb;more boolean;last_item jsonb;
begin
 if page_size is null or page_size not between 1 and 100 then raise exception using errcode='22023',message='Invalid celebration page';end if;
 with eligible as (
  select p.id,p.full_name,p.date_of_birth,community_private.verified_original_join_date(p.id) joined,
   community_private.birthday_consented(p.id) birthday_allowed
  from public.profiles p where p.account_status='active' and p.date_of_passing is null
   and nullif(btrim(p.full_name),'') is not null and (after_member is null or p.id>after_member)
   and exists(select from public.class_memberships m join public.classes c on c.id=m.class_id
    join public.dojos d on d.id=m.dojo_id and d.class_id=m.class_id
    where m.user_id=p.id and m.status='active' and c.is_active and d.active)
 ), due as (
  select e.*,
   e.birthday_allowed and public.memorial_anniversary_matches(e.date_of_birth,today) birthday_due,
   e.joined is not null and extract(year from today)>extract(year from e.joined)
    and public.memorial_anniversary_matches(e.joined,today) anniversary_due
  from eligible e
 ), page as (
  select d.* from due d where d.birthday_due or d.anniversary_due order by d.id limit page_size+1
 ), numbered as (select p.*,row_number() over(order by id) position from page p)
 select coalesce(jsonb_agg(jsonb_build_object('member_id',id,'name',full_name,'event_date',today,
  'events',(case when birthday_due then jsonb_build_array(jsonb_build_object('kind','birthday',
    'event_key','birthday:'||id::text||':'||extract(year from today)::integer::text)) else '[]'::jsonb end)
   ||(case when anniversary_due then jsonb_build_array(jsonb_build_object('kind','membership_anniversary',
    'event_key','membership_anniversary:'||id::text||':'||extract(year from today)::integer::text,
    'completed_years',extract(year from today)::integer-extract(year from joined)::integer)) else '[]'::jsonb end),
  'scopes',(select jsonb_agg(jsonb_build_object('class_id',s.class_id,'dojo_id',s.dojo_id) order by s.class_id,s.dojo_id)
   from (select distinct m.class_id,m.dojo_id from public.class_memberships m join public.classes c on c.id=m.class_id
    join public.dojos d on d.id=m.dojo_id and d.class_id=m.class_id where m.user_id=numbered.id and m.status='active' and c.is_active and d.active)s)) order by id)
  filter(where position<=page_size),'[]'::jsonb),count(*)>page_size into members,more from numbered;
 last_item:=members->(jsonb_array_length(members)-1);
 return jsonb_build_object('event_date',today,'members',members,'next_member',case when more then last_item->'member_id' end);
end$$;
revoke all on function community_private.original_join_evidence(uuid),community_private.verify_original_join_source(uuid,integer,jsonb),community_private.verified_original_join_date(uuid),community_private.due_member_celebrations(uuid,integer) from public,anon,authenticated,service_role;
commit;
