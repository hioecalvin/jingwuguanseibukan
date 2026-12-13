-- LOCAL REVIEW DRAFT. Additional-class approvals only; no registration/import
-- backfill, transfer or initial-member welcome is inferred from a membership row.
-- Install after the current wall readers/publication drafts. Defaults off.
begin;
create table community_private.live_enrollment_settings (
 singleton boolean primary key default true check(singleton),enabled boolean not null default false
);
insert into community_private.live_enrollment_settings values(true,false);
create table community_private.enrollment_links (
 request_id uuid primary key references public.class_enrollment_requests(id),
 membership_id uuid not null unique references public.class_memberships(id),
 post_id uuid not null unique references community_private.posts(announcement_id),
 member_id uuid not null references public.profiles(id),
 class_id uuid not null references public.classes(id),
 dojo_id uuid not null references public.dojos(id),
 manifest jsonb not null,revision integer not null default 1 check(revision>0),
 retracted boolean not null default false,recorded_at timestamptz not null default clock_timestamp()
);
create table community_private.enrollment_link_audit (
 id uuid primary key default gen_random_uuid(),post_id uuid not null references community_private.posts(announcement_id),
 revision integer not null,action text not null check(action in('attached','retracted')),
 recorded_at timestamptz not null default clock_timestamp(),unique(post_id,revision)
);
alter table community_private.live_enrollment_settings enable row level security;
alter table community_private.live_enrollment_settings force row level security;
alter table community_private.enrollment_links enable row level security;
alter table community_private.enrollment_links force row level security;
alter table community_private.enrollment_link_audit enable row level security;
alter table community_private.enrollment_link_audit force row level security;
revoke all on community_private.live_enrollment_settings,community_private.enrollment_links,community_private.enrollment_link_audit from public,anon,authenticated,service_role;
create trigger community_enrollment_audit_immutable before update or delete on community_private.enrollment_link_audit
 for each row execute function community_private.immutable_audit();

create function community_private.enrollment_manifest(target_request uuid) returns jsonb
language sql stable security definer set search_path=pg_catalog as $$
 select jsonb_build_object('request_id',r.id,'membership_id',m.id,'member_id',p.id,'name',p.full_name,
  'class_id',c.id,'class_name',c.name,'dojo_id',d.id,'dojo_name',d.name,'event_date',m.joined_date,
  'reviewed_by',r.reviewed_by,'reviewed_at',r.reviewed_at)
 from public.class_enrollment_requests r join public.class_memberships m on m.id=r.membership_id
 join public.profiles p on p.id=m.user_id join public.classes c on c.id=m.class_id
 join public.dojos d on d.id=r.dojo_id and d.class_id=c.id
 where r.id=target_request and r.status='approved' and r.user_id=m.user_id and r.class_id=m.class_id
  and m.joined_date is not null and isfinite(m.joined_date) and r.reviewed_by is not null and r.reviewed_at is not null
  and nullif(btrim(p.full_name),'') is not null and nullif(btrim(c.name),'') is not null and nullif(btrim(d.name),'') is not null;
 -- Current membership status/dojo are deliberately excluded: leaving or a later
 -- transfer does not rewrite the verified original enrollment event.
$$;
create function community_private.enrollment_source_current(target_post uuid) returns boolean
language sql stable security definer set search_path=pg_catalog as $$
 select not exists(select from community_private.enrollment_links where post_id=target_post)
 or exists(select from community_private.enrollment_links l join public.announcements a on a.id=l.post_id
  where l.post_id=target_post and not l.retracted and l.manifest=community_private.enrollment_manifest(l.request_id)
   and a.title='A New Martial Arts Journey!' and a.message=(l.manifest->>'name')||' has enrolled in '||
    (l.manifest->>'class_name')||' at '||(l.manifest->>'dojo_name')||'.');
$$;

create function community_private.attach_live_enrollment(target_request uuid,target_membership uuid) returns void
language plpgsql security definer set search_path=pg_catalog as $$
declare enabled_value boolean;facts jsonb;post uuid;begin
 select enabled into enabled_value from community_private.live_enrollment_settings where singleton for share;
 if not coalesce(enabled_value,false) then return;end if;
 if exists(select from community_private.enrollment_links where request_id=target_request) then return;end if;
 -- Only the same approval transaction may capture new provenance. The exact
 -- canonical function is patched below; arbitrary approved-row UPDATEs do not
 -- call this writer. No historical capture endpoint is exposed.
 if not exists(select from public.class_enrollment_requests r join public.class_memberships m on m.id=r.membership_id
  where r.id=target_request and r.membership_id=target_membership and r.status='approved'
   and r.reviewed_by=auth.uid() and r.reviewed_at=transaction_timestamp()
   and m.created_at=transaction_timestamp() and m.status::text='active' and m.dojo_id is not distinct from r.dojo_id
   and (public.is_active_super_admin(auth.uid()) or public.is_class_admin(r.class_id,r.dojo_id))
   and coalesce(public.is_active_app_user(auth.uid()),false)) then
  raise exception using errcode='22023',message='Verified live enrollment approval required';end if;
 -- Stabilize names and source scope through publication. A concurrent rename
 -- then sees the committed link and retracts it; no stale snapshot is exposed.
 perform p.id from public.profiles p join public.class_memberships m on m.user_id=p.id
  where m.id=target_membership for share of p;
 perform c.id from public.classes c join public.class_memberships m on m.class_id=c.id
  where m.id=target_membership for share of c;
 perform d.id from public.dojos d join public.class_memberships m on m.dojo_id=d.id
  where m.id=target_membership for share of d;
 if not exists(select from public.profiles p join public.class_memberships m on m.user_id=p.id
  where m.id=target_membership and p.account_status='active' and p.date_of_passing is null) then return;end if;
 facts:=community_private.enrollment_manifest(target_request);
 -- Do not invent a joining date/dojo, publish future events, or call a first
 -- enrollment an additional class. Initial registration needs its own adapter.
 if facts is null or (facts->>'event_date')::date>(clock_timestamp() at time zone 'Asia/Jakarta')::date
  or not exists(select from public.class_memberships m where m.user_id=(facts->>'member_id')::uuid
   and m.class_id<>(facts->>'class_id')::uuid and m.id<>target_membership) then return;end if;
 insert into public.announcements(title,message,class_id,published,created_by,announcement_type)
 values('A New Martial Arts Journey!',(facts->>'name')||' has enrolled in '||(facts->>'class_name')||' at '||(facts->>'dojo_name')||'.',
  (facts->>'class_id')::uuid,false,auth.uid(),'general') returning id into post;
 insert into community_private.posts(announcement_id,event_date,historical)
 values(post,(facts->>'event_date')::date,(facts->>'event_date')::date<(clock_timestamp() at time zone 'Asia/Jakarta')::date);
 insert into community_private.sources(source_key,post_id,revision) values('enrollment:'||target_request::text,post,1);
 insert into community_private.scopes(post_id,class_id,dojo_id) values(post,(facts->>'class_id')::uuid,(facts->>'dojo_id')::uuid);
 insert into community_private.tags(post_id,member_id) values(post,(facts->>'member_id')::uuid);
 insert into community_private.enrollment_links(request_id,membership_id,post_id,member_id,class_id,dojo_id,manifest)
 values(target_request,target_membership,post,(facts->>'member_id')::uuid,(facts->>'class_id')::uuid,(facts->>'dojo_id')::uuid,facts);
 insert into community_private.enrollment_link_audit(post_id,revision,action) values(post,1,'attached');
 insert into public.announcement_recipient_classes(announcement_id,class_id) values(post,(facts->>'class_id')::uuid);
 update public.announcements set published=true where id=post;
end$$;

create function community_private.reconcile_live_enrollment_mutation() returns trigger
language plpgsql security definer set search_path=pg_catalog as $$
declare candidate record;changed community_private.enrollment_links%rowtype;begin
 for candidate in select l.post_id from community_private.enrollment_links l where not l.retracted and (
  (tg_table_name='class_enrollment_requests' and l.request_id=old.id)
  or (tg_table_name='class_memberships' and l.membership_id=old.id)
  or (tg_table_name='profiles' and l.member_id=old.id)
  or (tg_table_name='classes' and l.class_id=old.id)
  or (tg_table_name='dojos' and l.dojo_id=old.id)
  or (tg_table_name='announcements' and l.post_id=old.id)) order by l.post_id
 loop
  update community_private.enrollment_links l set retracted=true,revision=l.revision+1
   where l.post_id=candidate.post_id and not l.retracted and not community_private.enrollment_source_current(l.post_id)
   returning l.* into changed;
  if found then
   update community_private.posts set retracted=true,source_revision=source_revision+1 where announcement_id=changed.post_id;
   update community_private.sources set revoked=true,revision=revision+1 where post_id=changed.post_id;
   insert into community_private.enrollment_link_audit(post_id,revision,action) values(changed.post_id,changed.revision,'retracted');
  end if;
 end loop;
 return null;
end$$;
create trigger community_enrollment_request_changed after update or delete on public.class_enrollment_requests for each row execute function community_private.reconcile_live_enrollment_mutation();
create trigger community_enrollment_membership_changed after update or delete on public.class_memberships for each row execute function community_private.reconcile_live_enrollment_mutation();
create trigger community_enrollment_profile_changed after update or delete on public.profiles for each row execute function community_private.reconcile_live_enrollment_mutation();
create trigger community_enrollment_class_changed after update or delete on public.classes for each row execute function community_private.reconcile_live_enrollment_mutation();
create trigger community_enrollment_dojo_changed after update or delete on public.dojos for each row execute function community_private.reconcile_live_enrollment_mutation();
create trigger community_enrollment_notice_changed after update or delete on public.announcements for each row execute function community_private.reconcile_live_enrollment_mutation();

create function community_private.reject_live_enrollment_email() returns trigger
language plpgsql security definer set search_path=pg_catalog as $$begin
 if new.reference_type='announcement' and exists(select from community_private.enrollment_links where post_id=new.reference_id) then
  raise exception using errcode='23514',message='Live enrollment wall email is disabled';end if;
 return new;
end$$;
create trigger community_enrollment_no_email before insert or update on public.email_outbox for each row execute function community_private.reject_live_enrollment_email();

-- Preserve all installed audience/source checks and suppress extra automatic
-- wall notifications. The existing enrollment decision notification is unchanged.
create function pg_temp.patch_live_enrollment(signature text,marker text,replacement text) returns void
language plpgsql as $$declare definition text;begin
 definition:=replace(pg_get_functiondef(signature::regprocedure),E'\r\n',E'\n');
 if (length(definition)-length(replace(definition,marker,'')))/length(marker)<>1 then
  raise exception 'Live enrollment marker changed: %',signature;end if;
 execute replace(definition,marker,replacement);
end$$;
select pg_temp.patch_live_enrollment('community_private.can_read(uuid)',
 'where p.announcement_id=target_post and not p.retracted and a.published',
 'where p.announcement_id=target_post and not p.retracted and a.published and community_private.enrollment_source_current(target_post)');
select pg_temp.patch_live_enrollment('community_private.notify_wall_published(uuid)',
 E'begin\n',E'begin\n if exists(select from community_private.enrollment_links where post_id=target_post) then return 0;end if;\n');
do $$begin
 if (select encode(sha256(convert_to(replace(prosrc,E'\r\n',E'\n'),'UTF8')),'hex') from pg_proc
  where oid='public.review_class_enrollment_request(uuid,text,text)'::regprocedure)<>'18966b7382d7ac04682d0c1169a481a4df6b23f6dc843885c0222a474e5064d1' then
  raise exception 'Review changed enrollment approval before live wall integration';end if;
end$$;
select pg_temp.patch_live_enrollment('public.review_class_enrollment_request(uuid,text,text)',
 E'  return jsonb_build_object(\n    ''success'',\n      true,\n\n    ''decision'',\n      ''approved'',',
 E'  perform community_private.attach_live_enrollment(target_request_id,new_membership_id);\n\n  return jsonb_build_object(\n    ''success'',\n      true,\n\n    ''decision'',\n      ''approved'',');
revoke all on function community_private.enrollment_manifest(uuid),community_private.enrollment_source_current(uuid),
 community_private.attach_live_enrollment(uuid,uuid),community_private.reconcile_live_enrollment_mutation(),
 community_private.reject_live_enrollment_email() from public,anon,authenticated,service_role;
commit;
