-- LOCAL DESIGN ONLY. Immutable associations for HELD review records, not an
-- enqueue/delivery API. Every reserved wall row must remain cancelled/unattempted.
-- No switch releases the hold. A future reviewed migration must add confirmed
-- destination/consent/lease/revision validation before considering delivery.
begin;
-- Stabilize the preflight against concurrent enqueues until the hold trigger is
-- installed. Otherwise an uncommitted prior row could escape the initial scan.
lock table public.email_outbox in share row exclusive mode;
do $$begin
 if exists(select from public.email_outbox where reference_type='community_wall' or email_type='wall_notice_v1') then
  raise exception using errcode='55000',message='Existing wall queue records require separate review';end if;
end$$;
create table community_private.wall_email_links (
 outbox_id uuid primary key references public.email_outbox(id) on delete restrict,
 post_id uuid not null references community_private.posts(announcement_id) on delete restrict,
 recipient_id uuid not null references public.profiles(id) on delete restrict,
 kind text not null check(kind='wall_notice_v1'),
 source_revision integer not null check(source_revision>0),
 source_snapshot jsonb not null,
 outbox_snapshot jsonb not null,
 linked_at timestamptz not null default clock_timestamp(),
 unique(post_id,recipient_id,kind,source_revision)
);
alter table community_private.wall_email_links enable row level security;
alter table community_private.wall_email_links force row level security;
revoke all on community_private.wall_email_links from public,anon,authenticated,service_role;
create trigger wall_email_links_immutable before update or delete on community_private.wall_email_links
 for each row execute function community_private.immutable_audit();

-- Hold explicit new wall records even before they have a link. Legacy records
-- without an authoritative post association cannot be inferred from their text;
-- they require separate inventory and must never be automatically backfilled.
create function community_private.hold_wall_email() returns trigger
language plpgsql security definer set search_path=pg_catalog as $$
declare reserved boolean;bound boolean;begin
 reserved:=new.reference_type='community_wall' or new.email_type='wall_notice_v1';
 if tg_op='UPDATE' then
  reserved:=coalesce(reserved,false) or old.reference_type='community_wall' or old.email_type='wall_notice_v1';
  bound:=exists(select from community_private.wall_email_links where outbox_id=old.id);
  if bound and (to_jsonb(new)-'updated_at') is distinct from (to_jsonb(old)-'updated_at') then
   raise exception using errcode='23514',message='Wall email review record is immutable';end if;
 else bound:=false;end if;
 if coalesce(reserved,false) or bound then
  if new.reference_type is distinct from 'community_wall' or new.email_type is distinct from 'wall_notice_v1'
   or new.status is distinct from 'cancelled' or new.attempts is distinct from 0
   or new.last_attempt_at is not null or new.sent_at is not null or new.failed_at is not null
   or new.next_attempt_at is not null or new.provider_message_id is not null then
   raise exception using errcode='23514',message='Wall email delivery is disabled';end if;
 end if;
 return new;
end$$;
-- AFTER sees the final result of existing normalization triggers; a violation
-- rolls back the entire statement. No historical rows are rewritten.
create trigger wall_email_hold after insert or update on public.email_outbox
 for each row execute function community_private.hold_wall_email();

create function community_private.wall_email_source_snapshot(target_post uuid) returns jsonb
language sql stable security definer set search_path=pg_catalog as $$
 select jsonb_build_object('announcement',jsonb_build_object('id',a.id,'title',a.title,'message',a.message,
   'class_id',a.class_id,'published',a.published),'post',to_jsonb(p),
  'scopes',coalesce((select jsonb_agg(to_jsonb(s) order by s.class_id,s.dojo_id) from community_private.scopes s where s.post_id=a.id),'[]'::jsonb),
  'sources',coalesce((select jsonb_agg(to_jsonb(s) order by s.source_key) from community_private.sources s where s.post_id=a.id),'[]'::jsonb),
  'tags',coalesce((select jsonb_agg(t.member_id order by t.member_id) from community_private.tags t where t.post_id=a.id),'[]'::jsonb),
  'photos',coalesce((select jsonb_agg(to_jsonb(i) order by i.position) from community_private.post_images i where i.post_id=a.id),'[]'::jsonb))
 from public.announcements a join community_private.posts p on p.announcement_id=a.id where a.id=target_post;
$$;

create function community_private.bind_wall_email_review(target_email uuid,target_post uuid,recipient uuid,expected_revision integer) returns uuid
language plpgsql security definer set search_path=pg_catalog as $$
declare item public.email_outbox%rowtype;post community_private.posts%rowtype;snapshot jsonb;prior community_private.wall_email_links%rowtype;
begin
 if target_email is null or target_post is null or recipient is null or expected_revision is null or expected_revision<1 then
  raise exception using errcode='22023',message='Explicit wall email review identity required';end if;
 select * into post from community_private.posts where announcement_id=target_post for update;
 if not found or post.source_revision<>expected_revision or not community_private.wall_delivery_audience_current(target_post,recipient) then
  raise exception using errcode='42501',message='Current wall recipient/source required';end if;
 select * into item from public.email_outbox where id=target_email for update;
 if not found or item.recipient_user_id is distinct from recipient or item.reference_id is distinct from target_post
  or item.reference_type is distinct from 'community_wall' or item.email_type is distinct from 'wall_notice_v1'
  or item.status<>'cancelled' or item.attempts<>0 or item.last_attempt_at is not null or item.sent_at is not null
  or item.failed_at is not null or item.next_attempt_at is not null or item.provider_message_id is not null
  or item.subject is distinct from 'New activity on your dojo wall'
  or item.template_data is distinct from jsonb_build_object('post_id',target_post,'source_revision',expected_revision)
  or item.dedupe_key is distinct from 'wall-review/'||target_post::text||'/'||recipient::text||'/'||expected_revision::text then
  raise exception using errcode='22023',message='Held wall email association mismatch';end if;
 snapshot:=community_private.wall_email_source_snapshot(target_post);
 select * into prior from community_private.wall_email_links where post_id=target_post and recipient_id=recipient
  and kind='wall_notice_v1' and source_revision=expected_revision;
 if found then
  if prior.outbox_id<>target_email or prior.source_snapshot is distinct from snapshot
   or prior.outbox_snapshot is distinct from (to_jsonb(item)-'updated_at') then
   raise exception using errcode='40001',message='Wall review changed; retain original evidence';end if;
  return prior.outbox_id;
 end if;
 insert into community_private.wall_email_links(outbox_id,post_id,recipient_id,kind,source_revision,source_snapshot,outbox_snapshot)
 values(target_email,target_post,recipient,'wall_notice_v1',expected_revision,snapshot,to_jsonb(item)-'updated_at');
 return target_email;
end$$;
revoke all on function community_private.hold_wall_email(),community_private.wall_email_source_snapshot(uuid),
 community_private.bind_wall_email_review(uuid,uuid,uuid,integer) from public,anon,authenticated,service_role;
commit;
