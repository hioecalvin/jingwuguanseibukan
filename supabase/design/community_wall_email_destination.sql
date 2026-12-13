-- LOCAL DESIGN ONLY. Read-only checks for held review records. Passing these
-- checks is NOT consent or send authorization; the hard queue hold stays intact.
-- Requires the canonical same-ID profile/Auth link and reviewed Auth columns.
begin;
create function community_private.wall_verified_email(recipient uuid) returns text
language sql stable security definer set search_path=pg_catalog as $$
 select lower(btrim(u.email)) from public.profiles p join auth.users u on u.id=p.id
 where p.id=recipient and p.auth_user_id=p.id and p.account_status='active' and p.date_of_passing is null
  and u.deleted_at is null and (u.banned_until is null or u.banned_until<=statement_timestamp())
  and u.email_confirmed_at is not null and u.email_confirmed_at<=statement_timestamp()
  and nullif(btrim(u.email_change),'') is null
  and lower(btrim(u.email))=lower(btrim(p.email))
  and length(lower(btrim(u.email))) between 3 and 254
  and lower(btrim(u.email)) ~ '^[^[:space:]@]+@[^[:space:]@]+\.[^[:space:]@]+$'
  and lower(btrim(u.email)) !~ '[[:cntrl:]]';
$$;
create function community_private.wall_email_destination_current(target_email uuid) returns boolean
language sql stable security definer set search_path=pg_catalog as $$
 select exists(
  select from community_private.wall_email_links l
  join public.email_outbox e on e.id=l.outbox_id
  where l.outbox_id=target_email and e.recipient_user_id=l.recipient_id
   and e.recipient_email=community_private.wall_verified_email(l.recipient_id)
   and e.recipient_email=l.outbox_snapshot->>'recipient_email'
 );
$$;

create function community_private.wall_email_review_evidence_current(target_email uuid) returns boolean
language sql stable security definer set search_path=pg_catalog as $$
 select exists(
  select from community_private.wall_email_links l join public.email_outbox e on e.id=l.outbox_id
  join community_private.posts p on p.announcement_id=l.post_id
  where l.outbox_id=target_email and e.status='cancelled' and e.attempts=0
   and l.source_revision=p.source_revision
   and (to_jsonb(e)-'updated_at')=l.outbox_snapshot
   and community_private.wall_email_source_snapshot(l.post_id)=l.source_snapshot
   and community_private.wall_delivery_audience_current(l.post_id,l.recipient_id)
   and community_private.wall_email_destination_current(target_email)
 );
$$;
revoke all on function community_private.wall_verified_email(uuid),community_private.wall_email_destination_current(uuid),
 community_private.wall_email_review_evidence_current(uuid) from public,anon,authenticated,service_role;
commit;
