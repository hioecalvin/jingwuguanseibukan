-- LOCAL DESIGN ONLY. Bind newly prepared HELD work to one immutable consent
-- version. This is not a send lease or an automatic enqueue/backfill mechanism.
begin;
create table community_private.wall_email_consent_links (
 outbox_id uuid primary key references community_private.wall_email_links(outbox_id) on delete restrict,
 member_id uuid not null references public.profiles(id),
 preference_version integer not null,
 consent_address text not null,
 linked_at timestamptz not null default clock_timestamp(),
 foreign key(member_id,preference_version) references community_private.wall_email_preference_audit(member_id,version)
);
alter table community_private.wall_email_consent_links enable row level security;
alter table community_private.wall_email_consent_links force row level security;
revoke all on community_private.wall_email_consent_links from public,anon,authenticated,service_role;
create trigger wall_email_consent_links_immutable before update or delete on community_private.wall_email_consent_links
 for each row execute function community_private.immutable_audit();

create function community_private.bind_consented_wall_email_review(target_email uuid,target_post uuid,recipient uuid,
 expected_revision integer,expected_preference_version integer) returns uuid
language plpgsql security definer set search_path=pg_catalog as $$
declare pref community_private.wall_email_preferences%rowtype;prior community_private.wall_email_consent_links%rowtype;bound uuid;begin
 if target_email is null or target_post is null or recipient is null or expected_revision is null or expected_revision<1
  or expected_preference_version is null or expected_preference_version<1 then
  raise exception using errcode='22023',message='Explicit wall email and consent identity required';end if;
 -- Match consent-save/Auth synchronization ordering before post/outbox locks.
 perform 1 from auth.users where id=recipient for share;
 perform 1 from public.profiles where id=recipient for update;
 select * into pref from community_private.wall_email_preferences where member_id=recipient for update;
 if not found or pref.version<>expected_preference_version or not community_private.wall_email_opted_in(recipient)
  or not exists(select from community_private.wall_email_preference_audit a where a.member_id=recipient and a.version=pref.version
   and a.enabled and a.consent_address=pref.consent_address) then
  raise exception using errcode='42501',message='Current explicit wall email consent required';end if;
 select * into prior from community_private.wall_email_consent_links where outbox_id=target_email;
 if found then
  if prior.member_id<>recipient or prior.preference_version<>pref.version or prior.consent_address<>pref.consent_address then
   raise exception using errcode='40001',message='Original consent cannot be replaced';end if;
 elsif exists(select from community_private.wall_email_links where outbox_id=target_email) then
  raise exception using errcode='40001',message='Existing unpinned work cannot acquire later consent';
 end if;
 bound:=community_private.bind_wall_email_review(target_email,target_post,recipient,expected_revision);
 -- queue_email uses transaction time for created_at. Rejecting an older
 -- timestamp is deliberately conservative, even if a transaction began earlier.
 if not community_private.wall_email_review_evidence_current(bound) or not exists(
  select from public.email_outbox e join community_private.wall_email_preference_audit a
   on a.member_id=recipient and a.version=pref.version
  where e.id=bound and e.recipient_email=pref.consent_address and e.created_at>=a.recorded_at) then
  raise exception using errcode='42501',message='New work with current destination and consent required';end if;
 if prior.outbox_id is null then
  insert into community_private.wall_email_consent_links(outbox_id,member_id,preference_version,consent_address)
  values(bound,recipient,pref.version,pref.consent_address);
 end if;
 return bound;
end$$;

create function community_private.wall_email_consented_review_current(target_email uuid) returns boolean
language sql stable security definer set search_path=pg_catalog as $$
 select community_private.wall_email_review_evidence_current(target_email) and exists(
  select from community_private.wall_email_consent_links pin
  join community_private.wall_email_links l on l.outbox_id=pin.outbox_id and l.recipient_id=pin.member_id
  join community_private.wall_email_preferences p on p.member_id=pin.member_id and p.version=pin.preference_version
  join community_private.wall_email_preference_audit a on a.member_id=pin.member_id and a.version=pin.preference_version
  where pin.outbox_id=target_email and p.enabled and a.enabled
   and p.consent_address=pin.consent_address and a.consent_address=pin.consent_address
   and pin.consent_address=l.outbox_snapshot->>'recipient_email'
   and community_private.wall_email_opted_in(pin.member_id));
$$;
revoke all on function community_private.bind_consented_wall_email_review(uuid,uuid,uuid,integer,integer),
 community_private.wall_email_consented_review_current(uuid) from public,anon,authenticated,service_role;
commit;
