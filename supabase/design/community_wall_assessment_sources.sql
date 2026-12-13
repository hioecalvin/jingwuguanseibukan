-- LOCAL DESIGN ONLY. Owner-only historical adapter, not a live grading hook.
-- Requires canonical assessment_batches/results/membership_grade_history and walls.
-- Reuses the original announcement. Never creates, edits or publishes its content.
begin;
create table community_private.assessment_links (
 post_id uuid primary key references community_private.posts(announcement_id),
 batch_id uuid not null unique references public.assessment_batches(id),
 manifest jsonb not null,
 revision integer not null default 1 check(revision>0),
 retracted boolean not null default false,
 attached_at timestamptz not null default clock_timestamp()
);
create table community_private.assessment_link_audit (
 id uuid primary key default gen_random_uuid(),
 post_id uuid not null references community_private.posts(announcement_id),
 batch_id uuid not null references public.assessment_batches(id),
 revision integer not null,
 action text not null check(action in('attached','retracted')),
 reason text not null check(reason in('verified_history','source_changed_or_revoked')),
 recorded_at timestamptz not null default clock_timestamp(),
 unique(post_id,revision)
);
alter table community_private.assessment_links enable row level security;
alter table community_private.assessment_links force row level security;
alter table community_private.assessment_link_audit enable row level security;
alter table community_private.assessment_link_audit force row level security;
revoke all on community_private.assessment_links,community_private.assessment_link_audit from public,anon,authenticated,service_role;
create trigger community_assessment_audit_immutable before update or delete on community_private.assessment_link_audit
for each row execute function community_private.immutable_audit();

-- No browser-supplied verified flag, grade, member, date, message or dojo.
-- The original snapshot dojo is authoritative; a later transfer must not rewrite it.
create function community_private.assessment_manifest(target_batch uuid) returns jsonb
language plpgsql stable security definer set search_path=pg_catalog as $$
declare batch public.assessment_batches%rowtype;notice public.announcements%rowtype;items jsonb;
begin
 select * into batch from public.assessment_batches where id=target_batch;
 if not found or batch.status<>'submitted' or batch.passed_count<1 or batch.candidate_count>500
  or batch.assessment_date is null or not isfinite(batch.assessment_date)
  or batch.assessment_date>=(current_timestamp at time zone 'Asia/Jakarta')::date then return null;end if;
 select * into notice from public.announcements where id=batch.announcement_id;
 if not found or not notice.published or notice.announcement_type<>'grading_results'
  or notice.class_id is distinct from batch.class_id then return null;end if;
 if batch.candidate_count<>(select count(*) from public.assessment_results where batch_id=target_batch)
  or batch.passed_count<>(select count(*) from public.assessment_results where batch_id=target_batch and outcome='pass')
  or batch.failed_count<>(select count(*) from public.assessment_results where batch_id=target_batch and outcome='fail')
  or batch.candidate_count<>batch.passed_count+batch.failed_count then return null;end if;
 if exists(select from public.assessment_results r
  left join public.class_memberships m on m.id=r.membership_id
  left join public.dojos d on d.id=r.dojo_id_snapshot
  left join public.membership_grade_history h on h.id=r.promotion_history_id
  where r.batch_id=target_batch and (r.assessment_date is distinct from batch.assessment_date
   or m.id is null or m.user_id is distinct from r.member_user_id or m.class_id is distinct from batch.class_id
   or r.outcome not in('pass','fail')
   or (r.outcome='fail' and r.promotion_history_id is not null)
   or (r.outcome='pass' and (d.id is null or d.class_id is distinct from batch.class_id
    or (batch.dojo_id is not null and batch.dojo_id is distinct from r.dojo_id_snapshot)
    or nullif(btrim(r.dojo_name_snapshot),'') is null or nullif(btrim(r.member_name_snapshot),'') is null
    or nullif(btrim(r.rank_to_name_snapshot),'') is null or h.id is null or h.revoked_at is not null
    or h.membership_id is distinct from r.membership_id or h.rank_id is distinct from r.rank_to_id
    or h.sub_rank_id is distinct from r.sub_rank_to_id or h.effective_date is distinct from r.assessment_date)))) then return null;end if;
 select jsonb_agg(jsonb_build_object('result_id',r.id,'member_id',r.member_user_id,'membership_id',r.membership_id,
  'member_name',r.member_name_snapshot,'dojo_id',r.dojo_id_snapshot,'dojo_name',r.dojo_name_snapshot,
  'grade_id',r.rank_to_id,'grade',r.rank_to_name_snapshot,'sub_grade_id',r.sub_rank_to_id,
  'sub_grade',r.sub_rank_to_name_snapshot,'history_id',r.promotion_history_id) order by r.id)
 into items from public.assessment_results r where r.batch_id=target_batch and r.outcome='pass';
 return jsonb_build_object('batch_id',batch.id,'post_id',notice.id,'class_id',batch.class_id,
  'event_date',batch.assessment_date,'title',notice.title,'message',notice.message,'results',items);
end$$;

-- Read-time validation prevents stale or revoked source facts being displayed even
-- before an owner reconciliation records the permanent retraction audit.
create function community_private.assessment_source_current(target_post uuid) returns boolean
language sql stable security definer set search_path=pg_catalog as $$
 select not exists(select from community_private.assessment_links where post_id=target_post)
 or exists(select from community_private.assessment_links l where l.post_id=target_post and not l.retracted
  and l.manifest=community_private.assessment_manifest(l.batch_id));
$$;
create or replace function community_private.can_read(target_post uuid) returns boolean
language sql stable security definer set search_path=pg_catalog as $$
 select coalesce(public.is_active_app_user(auth.uid()),false) and exists(
  select from community_private.posts p join public.announcements a on a.id=p.announcement_id
  where p.announcement_id=target_post and not p.retracted and a.published
   and community_private.assessment_source_current(target_post)
   and (public.is_active_super_admin(auth.uid()) or public.can_view_announcement(a.id,a.class_id) or community_private.can_moderate(a.id))
   and (community_private.can_moderate(target_post) or exists(
    select from community_private.scopes s join public.class_memberships m
     on m.class_id=s.class_id and m.dojo_id=s.dojo_id
    where s.post_id=target_post and m.user_id=auth.uid() and m.status::text in('active','break','break_1','break_2'))));
$$;

create function community_private.reconcile_assessment_history(target_batch uuid) returns jsonb
language plpgsql security definer set search_path=pg_catalog as $$
declare batch public.assessment_batches%rowtype;existing community_private.assessment_links%rowtype;
 verified jsonb;item jsonb;post uuid;class_record uuid;
begin
 if target_batch is null then raise exception using errcode='22023',message='Batch required';end if;
 -- Owner-only entry point: callers have no ability to supply source facts.
 perform pg_advisory_xact_lock(hashtextextended('community-assessment:'||target_batch::text,0));
 select * into batch from public.assessment_batches where id=target_batch for update;
 if not found then raise exception using errcode='22023',message='Verified assessment not available';end if;
 perform r.id from public.assessment_results r where r.batch_id=target_batch order by r.id for share;
 perform h.id from public.membership_grade_history h join public.assessment_results r on r.promotion_history_id=h.id where r.batch_id=target_batch order by h.id for share of h;
 perform m.id from public.class_memberships m join public.assessment_results r on r.membership_id=m.id where r.batch_id=target_batch order by m.id for share of m;
 perform d.id from public.dojos d join public.assessment_results r on r.dojo_id_snapshot=d.id where r.batch_id=target_batch order by d.id for share of d;
 perform a.id from public.announcements a where a.id=batch.announcement_id for share;
 select * into existing from community_private.assessment_links where batch_id=target_batch for update;
 verified:=community_private.assessment_manifest(target_batch);
 if existing.post_id is not null then
  if existing.retracted then return jsonb_build_object('post_id',existing.post_id,'state','retracted','changed',false);end if;
  if verified is not distinct from existing.manifest then return jsonb_build_object('post_id',existing.post_id,'state','linked','changed',false);end if;
  -- A changed batch may still contain other valid passes. Hide the entire original
  -- summary rather than silently rewriting it or congratulating a revoked result.
  update community_private.posts set retracted=true,source_revision=source_revision+1 where announcement_id=existing.post_id;
  update community_private.sources set revoked=true,revision=revision+1 where post_id=existing.post_id;
  update community_private.assessment_links set retracted=true,revision=revision+1 where post_id=existing.post_id;
  insert into community_private.assessment_link_audit(post_id,batch_id,revision,action,reason)
  values(existing.post_id,target_batch,existing.revision+1,'retracted','source_changed_or_revoked');
  return jsonb_build_object('post_id',existing.post_id,'state','retracted','changed',true);
 end if;
 if verified is null then raise exception using errcode='22023',message='Verified historical assessment evidence required';end if;
 post:=(verified->>'post_id')::uuid;class_record:=(verified->>'class_id')::uuid;
 if exists(select from community_private.posts where announcement_id=post) then
  raise exception using errcode='23505',message='Announcement already has a different wall source';end if;
 insert into community_private.posts(announcement_id,event_date,historical) values(post,(verified->>'event_date')::date,true);
 for item in select value from jsonb_array_elements(verified->'results') loop
  insert into community_private.sources(source_key,post_id,revision) values('promotion:'||(item->>'result_id'),post,1);
  insert into community_private.scopes(post_id,class_id,dojo_id) values(post,class_record,(item->>'dojo_id')::uuid) on conflict do nothing;
  insert into community_private.tags(post_id,member_id) values(post,(item->>'member_id')::uuid) on conflict do nothing;
 end loop;
 insert into community_private.assessment_links(post_id,batch_id,manifest) values(post,target_batch,verified);
 insert into community_private.assessment_link_audit(post_id,batch_id,revision,action,reason) values(post,target_batch,1,'attached','verified_history');
 return jsonb_build_object('post_id',post,'state','linked','changed',true);
end$$;
revoke all on function community_private.assessment_manifest(uuid),community_private.assessment_source_current(uuid),community_private.reconcile_assessment_history(uuid),community_private.can_read(uuid) from public,anon,authenticated,service_role;
commit;
