-- LOCAL REVIEW DRAFT ONLY. Install after historical assessment sources and
-- publication. Activation is owner-only and defaults off; no history replay.
-- Preserves the installed 096/097 submit implementation via checked markers.
begin;
-- Fail closed if the actual inbox writer has changed to include delivery.
do $$begin
 if encode(sha256(convert_to(replace(pg_get_functiondef('public.create_notification(uuid,text,text,text,text,uuid,jsonb)'::regprocedure),chr(13),''),'UTF8')),'hex')
  <> '364d2fa1239e68d39f4cbcaf04bfd1a1fa189467a8d4d111eb9601d9aea0902b' then
  raise exception 'Review changed notification writer before live wall integration';end if;
end$$;
create table community_private.live_assessment_settings (
 singleton boolean primary key default true check(singleton), enabled boolean not null default false
);
insert into community_private.live_assessment_settings values(true,false);
create table community_private.live_assessment_batches (
 batch_id uuid primary key references public.assessment_batches(id),
 captured_at timestamptz not null default clock_timestamp()
);
alter table community_private.live_assessment_settings enable row level security;
alter table community_private.live_assessment_settings force row level security;
alter table community_private.live_assessment_batches enable row level security;
alter table community_private.live_assessment_batches force row level security;
revoke all on community_private.live_assessment_settings,community_private.live_assessment_batches from public,anon,authenticated,service_role;
create trigger community_live_assessment_identity_immutable before update or delete on community_private.live_assessment_batches
 for each row execute function community_private.immutable_audit();
alter table community_private.assessment_link_audit drop constraint assessment_link_audit_reason_check;
alter table community_private.assessment_link_audit add constraint assessment_link_audit_reason_check
 check(reason in('verified_history','verified_live_submission','source_changed_or_revoked'));

create function community_private.lock_live_assessment_setting() returns boolean
language plpgsql security definer set search_path=pg_catalog as $$
declare enabled_value boolean;begin
 select enabled into enabled_value from community_private.live_assessment_settings where singleton for share;
 return coalesce(enabled_value,false);
end$$;

-- Copy the existing validator, changing only publication/date eligibility. All
-- count, history, membership, snapshot, class, dojo and grade checks are retained.
do $install$
declare definition text;marker text;begin
 definition:=replace(pg_get_functiondef('community_private.assessment_manifest(uuid)'::regprocedure),E'\r\n',E'\n');
 marker:='assessment_manifest(target_batch uuid)';
 if (length(definition)-length(replace(definition,marker,'')))/length(marker)<>1 then raise exception 'Assessment validator signature changed';end if;
 definition:=replace(definition,marker,'live_assessment_manifest(target_batch uuid, require_published boolean)');
 marker:='batch.assessment_date>=(current_timestamp';
 if (length(definition)-length(replace(definition,marker,'')))/length(marker)<>1 then raise exception 'Assessment date validator changed';end if;
 definition:=replace(definition,marker,'batch.assessment_date>(current_timestamp');
 marker:='not notice.published';
 if (length(definition)-length(replace(definition,marker,'')))/length(marker)<>1 then raise exception 'Assessment publication validator changed';end if;
 execute replace(definition,marker,'(require_published and not notice.published)');
end $install$;

-- Historical entry remains past-only for unattached sources. Existing live
-- links stay valid when the calendar advances and are reconciled by the same
-- immutable retraction machinery as historical links.
create or replace function community_private.assessment_manifest(target_batch uuid) returns jsonb
language sql stable security definer set search_path=pg_catalog as $$
 select community_private.live_assessment_manifest(target_batch,true)
 where exists(select from public.assessment_batches b where b.id=target_batch
  and (b.assessment_date<(current_timestamp at time zone 'Asia/Jakarta')::date
   or exists(select from community_private.live_assessment_batches x
    join community_private.assessment_links l on l.batch_id=x.batch_id where x.batch_id=target_batch)));
$$;

create function community_private.attach_live_assessment(target_batch uuid) returns void
language plpgsql security definer set search_path=pg_catalog as $$
declare verified jsonb;item jsonb;post uuid;class_record uuid;begin
 if not exists(select from community_private.live_assessment_batches where batch_id=target_batch) then
  raise exception using errcode='22023',message='Live submission provenance required';end if;
 perform pg_advisory_xact_lock(hashtextextended('community-assessment:'||target_batch::text,0));
 perform 1 from public.assessment_batches where id=target_batch for update;
 if exists(select from community_private.assessment_links where batch_id=target_batch) then return;end if;
 verified:=community_private.live_assessment_manifest(target_batch,false);
 if verified is null then raise exception using errcode='22023',message='Verified live assessment evidence required';end if;
 post:=(verified->>'post_id')::uuid;class_record:=(verified->>'class_id')::uuid;
 if exists(select from public.announcements where id=post and published) then
  raise exception using errcode='22023',message='Live announcement must be scoped before publishing';end if;
 insert into community_private.posts(announcement_id,event_date,historical)
 values(post,(verified->>'event_date')::date,(verified->>'event_date')::date<(current_timestamp at time zone 'Asia/Jakarta')::date);
 for item in select value from jsonb_array_elements(verified->'results') loop
  insert into community_private.sources(source_key,post_id,revision) values('promotion:'||(item->>'result_id'),post,1);
  insert into community_private.scopes(post_id,class_id,dojo_id) values(post,class_record,(item->>'dojo_id')::uuid) on conflict do nothing;
  insert into community_private.tags(post_id,member_id) values(post,(item->>'member_id')::uuid) on conflict do nothing;
 end loop;
 insert into community_private.assessment_links(post_id,batch_id,manifest) values(post,target_batch,verified);
 insert into community_private.assessment_link_audit(post_id,batch_id,revision,action,reason)
 values(post,target_batch,1,'attached','verified_live_submission');
 -- Canonical grading notices used their class_id as audience. Record that same
 -- class explicitly so the existing wall notifier can intersect snapshot dojos.
 insert into public.announcement_recipient_classes(announcement_id,class_id) values(post,class_record) on conflict do nothing;
 update public.announcements set published=true where id=post;
end$$;

-- A correction or revocation permanently retracts and audits the original
-- summary. Restoring the previous value never silently republishes it.
-- A source-row AFTER trigger already owns a row lock. Do not call the owner
-- attachment/reconciliation entry point here: it locks every sibling source,
-- which deadlocks concurrent corrections to two different rows of one batch.
-- Retraction needs only the existing link and projection rows, never other
-- source rows. Conditional UPDATE serializes duplicate retractions and keeps
-- the audit exactly once. The read-time manifest boundary remains in force.
create function community_private.retract_changed_live_assessment(target_batch uuid) returns void
language plpgsql security definer set search_path=pg_catalog as $$
declare changed community_private.assessment_links%rowtype;begin
 update community_private.assessment_links l
 set retracted=true,revision=l.revision+1
 where l.batch_id=target_batch and not l.retracted
  and exists(select from community_private.live_assessment_batches x where x.batch_id=l.batch_id)
  and l.manifest is distinct from community_private.assessment_manifest(l.batch_id)
 returning l.* into changed;
 if not found then return;end if;
 update community_private.posts set retracted=true,source_revision=source_revision+1
 where announcement_id=changed.post_id;
 update community_private.sources set revoked=true,revision=revision+1 where post_id=changed.post_id;
 insert into community_private.assessment_link_audit(post_id,batch_id,revision,action,reason)
 values(changed.post_id,target_batch,changed.revision,'retracted','source_changed_or_revoked');
end$$;

create function community_private.reconcile_live_assessment_mutation() returns trigger
language plpgsql security definer set search_path=pg_catalog as $$
declare batch_record uuid;begin
 for batch_record in
  select distinct l.batch_id from community_private.assessment_links l
  join community_private.live_assessment_batches x on x.batch_id=l.batch_id
  where not l.retracted and (
   (tg_table_name='assessment_batches' and l.batch_id=old.id)
   or (tg_table_name='announcements' and l.post_id=old.id)
   or (tg_table_name='assessment_results' and exists(select from public.assessment_batches b where b.id=l.batch_id and b.id=(to_jsonb(old)->>'batch_id')::uuid))
   or (tg_table_name='membership_grade_history' and exists(select from public.assessment_results r where r.batch_id=l.batch_id and r.promotion_history_id=old.id))
   or (tg_table_name='class_memberships' and exists(select from public.assessment_results r where r.batch_id=l.batch_id and r.membership_id=old.id))
   or (tg_table_name='dojos' and exists(select from public.assessment_results r where r.batch_id=l.batch_id and r.dojo_id_snapshot=old.id)))
  order by l.batch_id
 loop perform community_private.retract_changed_live_assessment(batch_record);end loop;
 return null;
end$$;
create trigger community_live_assessment_batch_changed after update or delete on public.assessment_batches for each row execute function community_private.reconcile_live_assessment_mutation();
create trigger community_live_assessment_result_changed after update or delete on public.assessment_results for each row execute function community_private.reconcile_live_assessment_mutation();
create trigger community_live_assessment_grade_changed after update or delete on public.membership_grade_history for each row execute function community_private.reconcile_live_assessment_mutation();
create trigger community_live_assessment_notice_changed after update or delete on public.announcements for each row execute function community_private.reconcile_live_assessment_mutation();
create trigger community_live_assessment_member_changed after update or delete on public.class_memberships for each row execute function community_private.reconcile_live_assessment_mutation();
create trigger community_live_assessment_dojo_changed after update or delete on public.dojos for each row execute function community_private.reconcile_live_assessment_mutation();

-- Grade notifications carry assessment_batch references rather than announcement
-- references. Apply the same current-source/audience boundary to both readers.
create function public.live_assessment_notification_visible(target_batch uuid) returns boolean
language sql stable security definer set search_path=pg_catalog as $$
 select not exists(select from community_private.live_assessment_batches where batch_id=target_batch)
 or exists(select from community_private.assessment_links l where l.batch_id=target_batch and community_private.can_read(l.post_id));
$$;
revoke all on function public.live_assessment_notification_visible(uuid) from public,anon,authenticated,service_role;
grant execute on function public.live_assessment_notification_visible(uuid) to authenticated,service_role;
create policy community_live_assessment_notification_boundary on public.notifications as restrictive for select to authenticated
 using(reference_type is distinct from 'assessment_batch' or public.live_assessment_notification_visible(reference_id));
-- SECURITY DEFINER inbox readers must repeat the assessment boundary; table RLS
-- alone cannot constrain their owner-privileged queries.
create or replace function community_private.notification_visible(owner_id uuid,ref_type text,ref_id uuid) returns boolean
language sql stable security definer set search_path=pg_catalog as $$
 select owner_id=auth.uid() and coalesce(public.is_active_app_user(auth.uid()),false)
  and (ref_type is distinct from 'announcement' or public.wall_allows_announcement_read(ref_id))
  and (ref_type is distinct from 'assessment_batch' or public.live_assessment_notification_visible(ref_id));
$$;

-- Check every marker before replacing the function; installation rolls back if
-- actual source code differs. Neither submit/finalize authorization nor 096/097
-- grading/date/certificate logic is replaced.
create function pg_temp.patch_live_assessment(signature text,marker text,replacement text) returns void
language plpgsql as $$declare definition text;begin
 definition:=replace(pg_get_functiondef(signature::regprocedure),E'\r\n',E'\n');
 if (length(definition)-length(replace(definition,marker,'')))/length(marker)<>1 then
  raise exception 'Live assessment integration marker changed: %',signature;end if;
 execute replace(definition,marker,replacement);
end$$;
-- Interaction writers must follow announcement -> post ordering. A correction
-- already owns its announcement row when its AFTER trigger retracts the post;
-- reversing these locks in like/comment writers would deadlock that correction.
select pg_temp.patch_live_assessment('community_private.lock_context(uuid)',
 E' perform p.announcement_id from community_private.posts p where p.announcement_id=target_post for update;\n perform a.id from public.announcements a where a.id=target_post for share;',
 E' perform a.id from public.announcements a where a.id=target_post for share;\n perform p.announcement_id from community_private.posts p where p.announcement_id=target_post for update;');
-- Reconciliation never changes the batch key. Use the weaker row lock so an
-- AFTER source trigger can append its batch-referencing audit while the owner
-- waits for that source row; FOR UPDATE would invert those two locks.
select pg_temp.patch_live_assessment('community_private.reconcile_assessment_history(uuid)',
 'select * into batch from public.assessment_batches where id=target_batch for update;',
 'select * into batch from public.assessment_batches where id=target_batch for no key update;');
select pg_temp.patch_live_assessment('public.submit_bulk_assessment(uuid,uuid,date,uuid,text,uuid,jsonb)',
 'new_announcement_id uuid;',E'new_announcement_id uuid;\n  live_wall_enabled boolean := false;');
select pg_temp.patch_live_assessment('public.submit_bulk_assessment(uuid,uuid,date,uuid,text,uuid,jsonb)',
 '  insert into public.assessment_batches (',E'  live_wall_enabled := community_private.lock_live_assessment_setting() and pass_count > 0;\n  insert into public.assessment_batches (');
select pg_temp.patch_live_assessment('public.submit_bulk_assessment(uuid,uuid,date,uuid,text,uuid,jsonb)',
 '  returning id, submitted_at into new_batch_id, batch_submitted_at;',
 E'  returning id, submitted_at into new_batch_id, batch_submitted_at;\n  if live_wall_enabled then\n    insert into community_private.live_assessment_batches(batch_id) values(new_batch_id);\n  end if;');
select pg_temp.patch_live_assessment('public.submit_bulk_assessment(uuid,uuid,date,uuid,text,uuid,jsonb)',
 E'      true,\n      ''grading_results'',',E'      not live_wall_enabled,\n      ''grading_results'',');
select pg_temp.patch_live_assessment('public.submit_bulk_assessment(uuid,uuid,date,uuid,text,uuid,jsonb)',
 E'    set announcement_id = new_announcement_id\n    where id = new_batch_id;',
 E'    set announcement_id = new_announcement_id\n    where id = new_batch_id;\n    if live_wall_enabled then perform community_private.attach_live_assessment(new_batch_id);end if;');
-- The original per-member promotion inbox insert runs before announcement
-- publication. Suppress it as well for opted-in backdated wall events; default-
-- off canonical assessments and today's notifications retain their behavior.
select pg_temp.patch_live_assessment('public.submit_bulk_assessment(uuid,uuid,date,uuid,text,uuid,jsonb)',
 E'    if validated_item ->> ''outcome'' = ''pass'' then\n      perform public.create_notification(',
 E'    if validated_item ->> ''outcome'' = ''pass'' and (not live_wall_enabled or assessment_date >= (current_timestamp at time zone ''Asia/Jakarta'')::date) then\n      perform public.create_notification(');

-- The captured canonical create_notification writes only to the in-app inbox.
-- Do not patch the unrelated legacy notification_outbox bridge: that trigger's
-- row type has no reference_type/reference_id. Reject any separate attempt to
-- enqueue email explicitly referencing an opted-in live assessment or its post.
create function community_private.is_live_assessment_reference(kind text,reference uuid) returns boolean
language sql stable security definer set search_path=pg_catalog as $$
 select (kind='assessment_batch' and exists(select from community_private.live_assessment_batches where batch_id=reference))
 or (kind='announcement' and exists(select from community_private.live_assessment_batches x
  join public.assessment_batches b on b.id=x.batch_id where b.announcement_id=reference));
$$;
create function community_private.reject_live_assessment_email() returns trigger
language plpgsql security definer set search_path=pg_catalog as $$begin
 if community_private.is_live_assessment_reference(new.reference_type,new.reference_id) then
  raise exception using errcode='23514',message='Live assessment email enqueue is disabled';end if;
 return new;
end$$;
create trigger community_live_assessment_no_email before insert or update on public.email_outbox
 for each row execute function community_private.reject_live_assessment_email();
revoke all on function community_private.lock_live_assessment_setting(),community_private.live_assessment_manifest(uuid,boolean),
 community_private.attach_live_assessment(uuid),community_private.retract_changed_live_assessment(uuid),community_private.reconcile_live_assessment_mutation(),
 community_private.is_live_assessment_reference(text,uuid),community_private.reject_live_assessment_email() from public,anon,authenticated,service_role;
commit;
