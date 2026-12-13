-- LOCAL DESIGN ONLY. Audience prerequisite, NOT permission to send email.
-- Requires the reviewed 040 announcement predicate and all three wall source guards.
-- No session/JWT impersonation; the recipient is explicit and these helpers are
-- owner-only. A future outbox gate must additionally verify immutable association,
-- lease, identity/confirmed address, email consent, revision and provider uncertainty.
begin;
-- 064 same-ID account link and 042 active Super Admin semantics, without the
-- caller-equality checks intended for browser-invoked public identity helpers.
create function community_private.recipient_is_active(recipient uuid) returns boolean
language sql stable security definer set search_path=pg_catalog as $$
 select exists(select from public.profiles p where p.id=recipient and p.auth_user_id=p.id
  and p.account_status='active' and p.date_of_passing is null);
$$;
create function community_private.recipient_is_super_admin(recipient uuid) returns boolean
language sql stable security definer set search_path=pg_catalog as $$
 select community_private.recipient_is_active(recipient)
  and exists(select from public.profiles p where p.id=recipient and p.is_super_admin);
$$;
create function community_private.recipient_can_moderate(target_post uuid,recipient uuid) returns boolean
language sql stable security definer set search_path=pg_catalog as $$
 select coalesce(community_private.recipient_is_active(recipient),false) and (
  coalesce(community_private.recipient_is_super_admin(recipient),false) or (
   exists(select from community_private.scopes s where s.post_id=target_post)
   and not exists(select from community_private.scopes s where s.post_id=target_post and not exists(
    select from public.dojo_admin_assignments a where a.user_id=recipient and a.active
     and a.dojo_id=s.dojo_id and a.class_id=s.class_id))));
$$;
create function community_private.recipient_can_view_announcement(target_announcement_id uuid,target_legacy_class_id uuid,recipient uuid) returns boolean
language sql stable security definer set search_path=pg_catalog as $$
  select
    exists (
      select 1
      from public.profiles as caller
      where caller.id = recipient
        and caller.account_status = 'active'
        and caller.date_of_passing is null
    )
    and (
      exists (
        select 1
        from public.announcement_recipient_classes as recipient_class
        join public.class_memberships as membership
          on membership.class_id = recipient_class.class_id
        where recipient_class.announcement_id = target_announcement_id
          and membership.user_id = recipient
          and membership.status in ('active','break','break_1','break_2')
      )
      or (
        not exists (
          select 1
          from public.announcement_recipient_classes as recipient_class
          where recipient_class.announcement_id = target_announcement_id
        )
        and (
          target_legacy_class_id is null
          or exists (
            select 1
            from public.class_memberships as membership
            where membership.user_id = recipient
              and membership.class_id = target_legacy_class_id
              and membership.status in ('active','break','break_1','break_2')
          )
        )
      )
    );
$$;
create function community_private.recipient_can_read(target_post uuid,recipient uuid) returns boolean
language sql stable security definer set search_path=pg_catalog as $$
 select coalesce(community_private.recipient_is_active(recipient),false) and exists(
  select from community_private.posts p join public.announcements a on a.id=p.announcement_id
  where p.announcement_id=target_post and not p.retracted and a.published
   and community_private.assessment_source_current(target_post)
   and community_private.celebration_source_current(target_post)
   and community_private.dojo_celebration_source_current(target_post)
   and (community_private.recipient_is_super_admin(recipient) or community_private.recipient_can_view_announcement(a.id,a.class_id,recipient) or community_private.recipient_can_moderate(a.id,recipient))
   and (community_private.recipient_can_moderate(target_post,recipient) or exists(
    select from community_private.scopes s join public.class_memberships m
     on m.class_id=s.class_id and m.dojo_id=s.dojo_id
    where s.post_id=target_post and m.user_id=recipient and m.status::text in('active','break','break_1','break_2'))));
$$;
create function community_private.wall_delivery_audience_current(target_post uuid,recipient uuid) returns boolean
language sql stable security definer set search_path=pg_catalog as $$
 select coalesce(community_private.recipient_can_read(target_post,recipient),false)
  and exists(select from community_private.posts p where p.announcement_id=target_post and not p.historical);
$$;
revoke all on function community_private.recipient_is_active(uuid),community_private.recipient_is_super_admin(uuid),community_private.recipient_can_moderate(uuid,uuid),
 community_private.recipient_can_view_announcement(uuid,uuid,uuid),community_private.recipient_can_read(uuid,uuid),
 community_private.wall_delivery_audience_current(uuid,uuid) from public,anon,authenticated,service_role;
commit;
