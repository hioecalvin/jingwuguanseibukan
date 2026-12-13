-- LOCAL REVIEW DRAFT. Completed member/admin transfer application only.
-- No historical import hook, scheduler activation, or additional delivery.
-- Requires the reviewed announcement-before-post interaction lock ordering.
begin;
create table community_private.live_transfer_settings(singleton boolean primary key default true check(singleton),enabled boolean not null default false);
insert into community_private.live_transfer_settings values(true,false);
create table community_private.transfer_links(
 history_id uuid primary key references public.dojo_migration_history(id),
 member_request_id uuid unique references public.dojo_transfer_requests(id),
 post_id uuid not null unique references community_private.posts(announcement_id),
 membership_id uuid not null references public.class_memberships(id),
 member_id uuid not null references public.profiles(id),class_id uuid not null references public.classes(id),
 from_dojo_id uuid not null references public.dojos(id),to_dojo_id uuid not null references public.dojos(id),
 manifest jsonb not null,revision integer not null default 1 check(revision>0),retracted boolean not null default false
);
create table community_private.transfer_link_audit(
 id uuid primary key default gen_random_uuid(),post_id uuid not null references community_private.posts(announcement_id),
 revision integer not null,action text not null check(action in('attached','retracted')),
 recorded_at timestamptz not null default clock_timestamp(),unique(post_id,revision)
);
alter table community_private.live_transfer_settings enable row level security;
alter table community_private.live_transfer_settings force row level security;
alter table community_private.transfer_links enable row level security;
alter table community_private.transfer_links force row level security;
alter table community_private.transfer_link_audit enable row level security;
alter table community_private.transfer_link_audit force row level security;
revoke all on community_private.live_transfer_settings,community_private.transfer_links,community_private.transfer_link_audit from public,anon,authenticated,service_role;
create trigger community_transfer_audit_immutable before update or delete on community_private.transfer_link_audit for each row execute function community_private.immutable_audit();

create function community_private.transfer_manifest(target_history uuid,member_request uuid) returns jsonb
language sql stable security definer set search_path=pg_catalog as $$
 select jsonb_build_object('history_id',h.id,'membership_id',m.id,'member_id',m.user_id,'name',p.full_name,
  'class_id',c.id,'class_name',c.name,'from_dojo_id',f.id,'from_dojo_name',f.name,'to_dojo_id',d.id,'to_dojo_name',d.name,
  'event_date',h.effective_date,'approved_by',h.approved_by,'approved_at',h.approved_at,'migration_type',h.migration_type,
  'member_request_id',member_request,'admin_request_id',h.request_id)
 from public.dojo_migration_history h join public.class_memberships m on m.id=h.membership_id
 join public.profiles p on p.id=m.user_id join public.classes c on c.id=m.class_id
 join public.dojos f on f.id=h.from_dojo_id and f.class_id=c.id
 join public.dojos d on d.id=h.to_dojo_id and d.class_id=c.id
 where h.id=target_history and f.id<>d.id and isfinite(h.effective_date)
  and h.approved_by is not null and h.approved_at is not null
  and nullif(btrim(p.full_name),'') is not null and nullif(btrim(c.name),'') is not null
  and nullif(btrim(f.name),'') is not null and nullif(btrim(d.name),'') is not null
  and ((h.migration_type='member_request' and h.request_id is null and exists(
   select from public.dojo_transfer_requests r where r.id=member_request and r.status='approved'
    and r.user_id=m.user_id and r.class_id=m.class_id and r.from_dojo_id=h.from_dojo_id and r.to_dojo_id=h.to_dojo_id
    and r.reviewed_by=h.approved_by and r.reviewed_at=h.approved_at))
   or (h.migration_type in('manual_admin','bulk_admin') and member_request is null and exists(
    select from public.admin_dojo_transfer_requests r where r.id=h.request_id and r.status='approved' and r.applied_at is not null
     and r.apply_error is null and r.apply_failed_at is null and r.membership_id=m.id and r.class_id=m.class_id
     and r.from_dojo_id=h.from_dojo_id and r.to_dojo_id=h.to_dojo_id and r.effective_date=h.effective_date
     and r.reviewed_by=h.approved_by and r.reviewed_at=h.approved_at)));
 -- Membership's current dojo/status are not original transfer facts. Later moves
 -- or inactivity must not erase an otherwise valid past transfer.
$$;
create function community_private.transfer_source_current(target_post uuid) returns boolean
language sql stable security definer set search_path=pg_catalog as $$
 select not exists(select from community_private.transfer_links where post_id=target_post)
 or exists(select from community_private.transfer_links l join public.announcements a on a.id=l.post_id
  where l.post_id=target_post and not l.retracted and l.manifest=community_private.transfer_manifest(l.history_id,l.member_request_id)
   and a.title='A New Dojo Journey!' and a.class_id=l.class_id
   and a.message=(l.manifest->>'name')||' has transferred from '||(l.manifest->>'from_dojo_name')||' to '||
    (l.manifest->>'to_dojo_name')||' for '||(l.manifest->>'class_name')||'.');
$$;
create function community_private.attach_live_transfer(target_history uuid,member_request uuid) returns void
language plpgsql security definer set search_path=pg_catalog as $$
declare on_value boolean;facts jsonb;post uuid;begin
 select enabled into on_value from community_private.live_transfer_settings where singleton for share;
 if not coalesce(on_value,false) then return;end if;
 if exists(select from community_private.transfer_links where history_id=target_history) then return;end if;
 facts:=community_private.transfer_manifest(target_history,member_request);
 if facts is null or (facts->>'event_date')::date>(clock_timestamp() at time zone 'Asia/Jakarta')::date then
  raise exception using errcode='22023',message='Verified completed transfer required';end if;
 if not exists(select from public.dojo_migration_history h join public.class_memberships m on m.id=h.membership_id
  where h.id=target_history and h.migrated_at=transaction_timestamp() and m.dojo_id=h.to_dojo_id
   and (member_request is not null or exists(select from public.admin_dojo_transfer_requests r where r.id=h.request_id and r.applied_at=transaction_timestamp()))) then
  raise exception using errcode='22023',message='Transfer must be captured by its application transaction';end if;
 insert into public.announcements(title,message,class_id,published,created_by,announcement_type)
 values('A New Dojo Journey!',(facts->>'name')||' has transferred from '||(facts->>'from_dojo_name')||' to '||
 (facts->>'to_dojo_name')||' for '||(facts->>'class_name')||'.',(facts->>'class_id')::uuid,false,(facts->>'approved_by')::uuid,'general') returning id into post;
 insert into community_private.posts(announcement_id,event_date,historical)
 values(post,(facts->>'event_date')::date,(facts->>'event_date')::date<(clock_timestamp() at time zone 'Asia/Jakarta')::date);
 insert into community_private.sources(source_key,post_id,revision) values('transfer:'||target_history::text,post,1);
 -- Publish only to the destination dojo audience; the source dojo is a fact in
 -- the milestone, not permission to broaden its audience.
 insert into community_private.scopes(post_id,class_id,dojo_id) values(post,(facts->>'class_id')::uuid,(facts->>'to_dojo_id')::uuid);
 insert into community_private.tags(post_id,member_id) values(post,(facts->>'member_id')::uuid);
 insert into community_private.transfer_links(history_id,member_request_id,post_id,membership_id,member_id,class_id,from_dojo_id,to_dojo_id,manifest)
 values(target_history,member_request,post,(facts->>'membership_id')::uuid,(facts->>'member_id')::uuid,(facts->>'class_id')::uuid,(facts->>'from_dojo_id')::uuid,(facts->>'to_dojo_id')::uuid,facts);
 insert into community_private.transfer_link_audit(post_id,revision,action) values(post,1,'attached');
 insert into public.announcement_recipient_classes values(post,(facts->>'class_id')::uuid);
 update public.announcements set published=true where id=post;
end$$;
create function community_private.attach_applied_admin_transfer(target_request uuid) returns void
language plpgsql security definer set search_path=pg_catalog as $$declare h uuid;begin
 select id into h from public.dojo_migration_history where request_id=target_request;
 if h is not null then perform community_private.attach_live_transfer(h,null);end if;
end$$;
create function community_private.reconcile_live_transfer_mutation() returns trigger
language plpgsql security definer set search_path=pg_catalog as $$
declare candidate record;changed community_private.transfer_links%rowtype;begin
 for candidate in select l.post_id from community_private.transfer_links l where not l.retracted and (
  (tg_table_name='dojo_migration_history' and l.history_id=old.id)
  or (tg_table_name='dojo_transfer_requests' and l.member_request_id=old.id)
  or (tg_table_name='admin_dojo_transfer_requests' and (l.manifest->>'admin_request_id')::uuid=old.id)
  or (tg_table_name='class_memberships' and l.membership_id=old.id)
  or (tg_table_name='profiles' and l.member_id=old.id)
  or (tg_table_name='classes' and l.class_id=old.id)
  or (tg_table_name='dojos' and old.id in(l.from_dojo_id,l.to_dojo_id))
  or (tg_table_name='announcements' and l.post_id=old.id)) order by l.post_id
 loop
  update community_private.transfer_links l set retracted=true,revision=l.revision+1
   where l.post_id=candidate.post_id and not l.retracted and not community_private.transfer_source_current(l.post_id)
   returning l.* into changed;
  if found then
   update community_private.posts set retracted=true,source_revision=source_revision+1 where announcement_id=changed.post_id;
   update community_private.sources set revoked=true,revision=revision+1 where post_id=changed.post_id;
   insert into community_private.transfer_link_audit(post_id,revision,action) values(changed.post_id,changed.revision,'retracted');
  end if;
 end loop;return null;
end$$;
do $$declare t text;begin foreach t in array array['dojo_migration_history','dojo_transfer_requests','admin_dojo_transfer_requests','class_memberships','profiles','classes','dojos','announcements'] loop
 execute format('create trigger community_transfer_changed after update or delete on public.%I for each row execute function community_private.reconcile_live_transfer_mutation()',t);
end loop;end$$;
create function community_private.reject_live_transfer_email() returns trigger
language plpgsql security definer set search_path=pg_catalog as $$begin
 if new.reference_type='announcement' and exists(select from community_private.transfer_links where post_id=new.reference_id) then
  raise exception using errcode='23514',message='Live transfer wall email is disabled';end if;return new;
end$$;
create trigger community_transfer_no_email before insert or update on public.email_outbox for each row execute function community_private.reject_live_transfer_email();
create function pg_temp.patch_live_transfer(signature text,marker text,replacement text) returns void
language plpgsql as $$declare definition text;begin
 definition:=replace(pg_get_functiondef(signature::regprocedure),E'\r\n',E'\n');
 if (length(definition)-length(replace(definition,marker,'')))/length(marker)<>1 then raise exception 'Live transfer marker changed: %',signature;end if;
 execute replace(definition,marker,replacement);
end$$;
select pg_temp.patch_live_transfer('community_private.can_read(uuid)',
 'where p.announcement_id=target_post and not p.retracted and a.published',
 'where p.announcement_id=target_post and not p.retracted and a.published and community_private.transfer_source_current(target_post)');
select pg_temp.patch_live_transfer('community_private.notify_wall_published(uuid)',E'begin\n',
 E'begin\n if exists(select from community_private.transfer_links where post_id=target_post) then return 0;end if;\n');
do $$begin if (select encode(sha256(convert_to(replace(prosrc,E'\r\n',E'\n'),'UTF8')),'hex') from pg_proc where oid='public.review_dojo_transfer(uuid,public.request_status,text)'::regprocedure)<>'ede428e9e58b0b1d17b56285963f0c5c19ce357836193242f3c2dd7805c6285e' then raise exception 'Review changed transfer writer: review_dojo_transfer';end if;end$$;
select pg_temp.patch_live_transfer('public.review_dojo_transfer(uuid,public.request_status,text)','  to_name text;','  to_name text;
  wall_history_id uuid;');
select pg_temp.patch_live_transfer('public.review_dojo_transfer(uuid,public.request_status,text)','      auth.uid(),
      now()
    );','      auth.uid(),
      now()
    ) returning id into wall_history_id;');
select pg_temp.patch_live_transfer('public.review_dojo_transfer(uuid,public.request_status,text)','      m.id;

  end if;','      m.id;

    perform community_private.attach_live_transfer(wall_history_id,r.id);
  end if;');
do $$begin if (select encode(sha256(convert_to(replace(prosrc,E'\r\n',E'\n'),'UTF8')),'hex') from pg_proc where oid='public.review_admin_dojo_transfer(uuid,text,text)'::regprocedure)<>'922768ed6dd658285f27bee237741c661d948c56190ccfbad084564da3a7f9c0' then raise exception 'Review changed transfer writer: review_admin_dojo_transfer';end if;end$$;
select pg_temp.patch_live_transfer('public.review_admin_dojo_transfer(uuid,text,text)','      request_record.id;

  end if;','      request_record.id;

    perform community_private.attach_applied_admin_transfer(request_record.id);
  end if;');
do $$begin if (select encode(sha256(convert_to(replace(prosrc,E'\r\n',E'\n'),'UTF8')),'hex') from pg_proc where oid='public.review_admin_dojo_transfer_batch(uuid,text,text)'::regprocedure)<>'24991438b3f4aed9dd09f0494c8c213cda1e92a897257ccf9efe7e6c6aab5229' then raise exception 'Review changed transfer writer: review_admin_dojo_transfer_batch';end if;end$$;
select pg_temp.patch_live_transfer('public.review_admin_dojo_transfer_batch(uuid,text,text)','        row_record.id;

    end if;','        row_record.id;

      perform community_private.attach_applied_admin_transfer(row_record.id);
    end if;');
do $$begin if (select encode(sha256(convert_to(replace(prosrc,E'\r\n',E'\n'),'UTF8')),'hex') from pg_proc where oid='public.apply_due_admin_dojo_transfers()'::regprocedure)<>'cfa6ce81d1330c369f386d2f4477a84badba02a2d38cb6b92363962bc66d5a9e' then raise exception 'Review changed transfer writer: apply_due_admin_dojo_transfers';end if;end$$;
select pg_temp.patch_live_transfer('public.apply_due_admin_dojo_transfers()','    applied_count :=','    perform community_private.attach_applied_admin_transfer(transfer_record.id);

    applied_count :=');

revoke all on function community_private.transfer_manifest(uuid,uuid),community_private.transfer_source_current(uuid),community_private.attach_live_transfer(uuid,uuid),community_private.attach_applied_admin_transfer(uuid),community_private.reconcile_live_transfer_mutation(),community_private.reject_live_transfer_email() from public,anon,authenticated,service_role;
commit;
