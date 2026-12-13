-- LOCAL REVIEW DRAFT. First signup approval only, never claims/imports.
-- Existing imported members require a separate reviewed original-join projection.
-- Names, contact verification or Auth creation are not a membership event.
-- Install after the current wall readers/publication drafts. Defaults off.
begin;
create table community_private.live_welcome_settings (
 singleton boolean primary key default true check(singleton),enabled boolean not null default false
);
insert into community_private.live_welcome_settings values(true,false);
create table community_private.welcome_links (
 request_id uuid primary key references public.class_requests(id),
 membership_id uuid not null unique references public.class_memberships(id),
 post_id uuid not null unique references community_private.posts(announcement_id),
 member_id uuid not null references public.profiles(id),
 class_id uuid not null references public.classes(id),
 dojo_id uuid not null references public.dojos(id),
 manifest jsonb not null,revision integer not null default 1 check(revision>0),
 retracted boolean not null default false,recorded_at timestamptz not null default clock_timestamp()
);
create table community_private.welcome_link_audit (
 id uuid primary key default gen_random_uuid(),post_id uuid not null references community_private.posts(announcement_id),
 revision integer not null,action text not null check(action in('attached','retracted')),
 recorded_at timestamptz not null default clock_timestamp(),unique(post_id,revision)
);
alter table community_private.live_welcome_settings enable row level security;
alter table community_private.live_welcome_settings force row level security;
alter table community_private.welcome_links enable row level security;
alter table community_private.welcome_links force row level security;
alter table community_private.welcome_link_audit enable row level security;
alter table community_private.welcome_link_audit force row level security;
revoke all on community_private.live_welcome_settings,community_private.welcome_links,community_private.welcome_link_audit from public,anon,authenticated,service_role;
create trigger community_welcome_audit_immutable before update or delete on community_private.welcome_link_audit
 for each row execute function community_private.immutable_audit();

create function community_private.welcome_manifest(target_request uuid,target_membership uuid) returns jsonb
language sql stable security definer set search_path=pg_catalog as $$
 select jsonb_build_object('request_id',r.id,'membership_id',m.id,'member_id',p.id,'name',p.full_name,
  'class_id',c.id,'class_name',c.name,'dojo_id',d.id,'dojo_name',d.name,'event_date',m.joined_date,
  'reviewed_by',r.reviewed_by,'reviewed_at',r.reviewed_at)
 from public.class_requests r join public.class_memberships m on m.id=target_membership
 join public.profiles p on p.id=m.user_id join public.classes c on c.id=m.class_id
 join public.dojos d on d.id=r.dojo_id and d.class_id=c.id
 where r.id=target_request and r.status='approved' and r.user_id=m.user_id and r.class_id=m.class_id
  and m.joined_date is not null and isfinite(m.joined_date) and r.reviewed_by is not null and r.reviewed_at is not null
  and nullif(btrim(p.full_name),'') is not null and nullif(btrim(c.name),'') is not null and nullif(btrim(d.name),'') is not null;
 -- Current membership status/dojo are deliberately excluded: leaving or a later
 -- transfer does not rewrite the verified original enrollment event.
$$;
create function community_private.welcome_source_current(target_post uuid) returns boolean
language sql stable security definer set search_path=pg_catalog as $$
 select not exists(select from community_private.welcome_links where post_id=target_post)
 or exists(select from community_private.welcome_links l join public.announcements a on a.id=l.post_id
  where l.post_id=target_post and not l.retracted and l.manifest=community_private.welcome_manifest(l.request_id,l.membership_id)
   and a.title='Welcome to '||(l.manifest->>'dojo_name')||'!' and a.class_id=l.class_id and a.message=(l.manifest->>'name')||' has officially joined '||
    (l.manifest->>'dojo_name')||' as a '||(l.manifest->>'class_name')||' student.');
$$;

create function community_private.attach_live_welcome(target_request uuid,target_membership uuid) returns void
language plpgsql security definer set search_path=pg_catalog as $$
declare enabled_value boolean;facts jsonb;post uuid;begin
 select enabled into enabled_value from community_private.live_welcome_settings where singleton for share;
 if not coalesce(enabled_value,false) then return;end if;
 if exists(select from community_private.welcome_links where request_id=target_request) then return;end if;
 -- Only the same approval transaction may capture new provenance. The exact
 -- canonical function is patched below; arbitrary approved-row UPDATEs do not
 -- call this writer. No historical capture endpoint is exposed.
 if not exists(select from public.class_requests r join public.class_memberships m on m.id=target_membership
  where r.id=target_request and r.user_id=m.user_id and r.class_id=m.class_id and r.status='approved'
   and r.reviewed_by=auth.uid() and r.reviewed_at>=transaction_timestamp()
   and m.created_at=transaction_timestamp() and m.status::text='active' and m.dojo_id is not distinct from r.dojo_id
   and public.is_active_super_admin(auth.uid())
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
 facts:=community_private.welcome_manifest(target_request,target_membership);
 -- First-join classification is captured under the profile lock before the
 -- canonical upsert. Recheck only new same-transaction membership, stored date
 -- and signup provenance here; a claim/import never calls this function.
 if facts is null or (facts->>'event_date')::date>(clock_timestamp() at time zone 'Asia/Jakarta')::date
  or not exists(select from public.profiles p where p.id=(facts->>'member_id')::uuid and p.member_origin='signup')
  or exists(select from public.class_memberships m where m.user_id=(facts->>'member_id')::uuid and m.id<>target_membership)
  then return;end if;
 insert into public.announcements(title,message,class_id,published,created_by,announcement_type)
 values('Welcome to '||(facts->>'dojo_name')||'!',(facts->>'name')||' has officially joined '||(facts->>'dojo_name')||' as a '||(facts->>'class_name')||' student.',
  (facts->>'class_id')::uuid,false,auth.uid(),'general') returning id into post;
 insert into community_private.posts(announcement_id,event_date,historical)
 values(post,(facts->>'event_date')::date,(facts->>'event_date')::date<(clock_timestamp() at time zone 'Asia/Jakarta')::date);
 insert into community_private.sources(source_key,post_id,revision) values('welcome:'||target_request::text,post,1);
 insert into community_private.scopes(post_id,class_id,dojo_id) values(post,(facts->>'class_id')::uuid,(facts->>'dojo_id')::uuid);
 insert into community_private.tags(post_id,member_id) values(post,(facts->>'member_id')::uuid);
 insert into community_private.welcome_links(request_id,membership_id,post_id,member_id,class_id,dojo_id,manifest)
 values(target_request,target_membership,post,(facts->>'member_id')::uuid,(facts->>'class_id')::uuid,(facts->>'dojo_id')::uuid,facts);
 insert into community_private.welcome_link_audit(post_id,revision,action) values(post,1,'attached');
 insert into public.announcement_recipient_classes(announcement_id,class_id) values(post,(facts->>'class_id')::uuid);
 update public.announcements set published=true where id=post;
end$$;

create function community_private.reconcile_live_welcome_mutation() returns trigger
language plpgsql security definer set search_path=pg_catalog as $$
declare candidate record;changed community_private.welcome_links%rowtype;begin
 for candidate in select l.post_id from community_private.welcome_links l where not l.retracted and (
  (tg_table_name='class_requests' and l.request_id=old.id)
  or (tg_table_name='class_memberships' and l.membership_id=old.id)
  or (tg_table_name='profiles' and l.member_id=old.id)
  or (tg_table_name='classes' and l.class_id=old.id)
  or (tg_table_name='dojos' and l.dojo_id=old.id)
  or (tg_table_name='announcements' and l.post_id=old.id)) order by l.post_id
 loop
  update community_private.welcome_links l set retracted=true,revision=l.revision+1
   where l.post_id=candidate.post_id and not l.retracted and not community_private.welcome_source_current(l.post_id)
   returning l.* into changed;
  if found then
   update community_private.posts set retracted=true,source_revision=source_revision+1 where announcement_id=changed.post_id;
   update community_private.sources set revoked=true,revision=revision+1 where post_id=changed.post_id;
   insert into community_private.welcome_link_audit(post_id,revision,action) values(changed.post_id,changed.revision,'retracted');
  end if;
 end loop;
 return null;
end$$;
create trigger community_welcome_request_changed after update or delete on public.class_requests for each row execute function community_private.reconcile_live_welcome_mutation();
create trigger community_welcome_membership_changed after update or delete on public.class_memberships for each row execute function community_private.reconcile_live_welcome_mutation();
create trigger community_welcome_profile_changed after update or delete on public.profiles for each row execute function community_private.reconcile_live_welcome_mutation();
create trigger community_welcome_class_changed after update or delete on public.classes for each row execute function community_private.reconcile_live_welcome_mutation();
create trigger community_welcome_dojo_changed after update or delete on public.dojos for each row execute function community_private.reconcile_live_welcome_mutation();
create trigger community_welcome_notice_changed after update or delete on public.announcements for each row execute function community_private.reconcile_live_welcome_mutation();

create function community_private.reject_live_welcome_email() returns trigger
language plpgsql security definer set search_path=pg_catalog as $$begin
 if new.reference_type='announcement' and exists(select from community_private.welcome_links where post_id=new.reference_id) then
  raise exception using errcode='23514',message='Live enrollment wall email is disabled';end if;
 return new;
end$$;
create trigger community_welcome_no_email before insert or update on public.email_outbox for each row execute function community_private.reject_live_welcome_email();

-- Preserve all installed audience/source checks and suppress extra automatic
-- wall notifications. The existing enrollment decision notification is unchanged.
create function pg_temp.patch_live_welcome(signature text,marker text,replacement text) returns void
language plpgsql as $$declare definition text;begin
 definition:=replace(pg_get_functiondef(signature::regprocedure),E'\r\n',E'\n');
 if (length(definition)-length(replace(definition,marker,'')))/length(marker)<>1 then
  raise exception 'Live enrollment marker changed: %',signature;end if;
 execute replace(definition,marker,replacement);
end$$;
select pg_temp.patch_live_welcome('community_private.can_read(uuid)',
 'where p.announcement_id=target_post and not p.retracted and a.published',
 'where p.announcement_id=target_post and not p.retracted and a.published and community_private.welcome_source_current(target_post)');
select pg_temp.patch_live_welcome('community_private.notify_wall_published(uuid)',
 E'begin\n',E'begin\n if exists(select from community_private.welcome_links where post_id=target_post) then return 0;end if;\n');
do $$begin
 if (select encode(sha256(convert_to(replace(prosrc,E'\r\n',E'\n'),'UTF8')),'hex') from pg_proc
  where oid='public.review_class_request_with_level(uuid,public.request_status,text,public.membership_level)'::regprocedure)<>'30cb46467e12407fde63e21af744c7a741c953240e209a4fc993a156550c0f74' then
  raise exception 'Review changed initial approval before welcome integration';end if;
end$$;
select pg_temp.patch_live_welcome('public.review_class_request_with_level(uuid,public.request_status,text,public.membership_level)',
 '  generated_member_id text := null;',E'  generated_member_id text := null;\n  wall_first_join boolean := false;');
select pg_temp.patch_live_welcome('public.review_class_request_with_level(uuid,public.request_status,text,public.membership_level)',
 E'  if not found then\n    raise exception ''Registration profile not found'';\n  end if;',
 E'  if not found then\n    raise exception ''Registration profile not found'';\n  end if;\n  wall_first_join := profile_record.member_origin=''signup''\n    and nullif(btrim(profile_record.registration_number),'''') is null\n    and not exists(select from public.class_memberships m where m.user_id=request_record.user_id)\n    and not exists(select from public.class_requests r where r.user_id=request_record.user_id and r.status=''approved'');');
select pg_temp.patch_live_welcome('public.review_class_request_with_level(uuid,public.request_status,text,public.membership_level)',
 '  return membership_id;',E'  if decision=''approved'' and wall_first_join then\n    perform community_private.attach_live_welcome(target_request_id,membership_id);\n  end if;\n  return membership_id;');
revoke all on function community_private.welcome_manifest(uuid,uuid),community_private.welcome_source_current(uuid),
 community_private.attach_live_welcome(uuid,uuid),community_private.reconcile_live_welcome_mutation(),
 community_private.reject_live_welcome_email() from public,anon,authenticated,service_role;
commit;
