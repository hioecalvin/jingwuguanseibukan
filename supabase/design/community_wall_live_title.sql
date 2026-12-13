-- LOCAL REVIEW CANDIDATE. No activation, historical import, worker or delivery.
-- Capture only through the real grant transaction; published scope is not inferred
-- from a later membership. Past awards without original dojo evidence stay held.
begin;
create table community_private.live_title_settings(singleton boolean primary key default true check(singleton),enabled boolean not null default false);
insert into community_private.live_title_settings values(true,false);
create table community_private.title_links(
 history_id uuid primary key references public.membership_title_history(id),
 membership_id uuid not null references public.class_memberships(id),
 member_id uuid not null references public.profiles(id),class_id uuid not null references public.classes(id),
 dojo_id uuid not null references public.dojos(id),manifest jsonb not null,
 post_id uuid unique references community_private.posts(announcement_id),
 revision integer not null default 1 check(revision>0),retracted boolean not null default false
);
create table community_private.title_link_audit(
 history_id uuid not null references community_private.title_links(history_id),revision integer not null,
 action text not null check(action in('captured','published','retracted')),
 recorded_at timestamptz not null default clock_timestamp(),primary key(history_id,revision)
);
alter table community_private.live_title_settings enable row level security;
alter table community_private.live_title_settings force row level security;
alter table community_private.title_links enable row level security;
alter table community_private.title_links force row level security;
alter table community_private.title_link_audit enable row level security;
alter table community_private.title_link_audit force row level security;
revoke all on community_private.live_title_settings,community_private.title_links,community_private.title_link_audit from public,anon,authenticated,service_role;
create trigger community_title_audit_immutable before update or delete on community_private.title_link_audit for each row execute function community_private.immutable_audit();

create function community_private.title_manifest(target_history uuid,original_dojo uuid) returns jsonb
language sql stable security definer set search_path=pg_catalog as $$
 select jsonb_build_object('history_id',h.id,'membership_id',m.id,'member_id',p.id,'name',p.full_name,
  'class_id',c.id,'class_name',c.name,'dojo_id',d.id,'dojo_name',d.name,'event_date',h.effective_date,
  'title_level',h.title_level,'title_name',public.get_membership_title_name(c.id,h.title_level),'granted_by',h.granted_by)
 from public.membership_title_history h join public.class_memberships m on m.id=h.membership_id
 join public.profiles p on p.id=m.user_id join public.classes c on c.id=m.class_id
 join public.dojos d on d.id=original_dojo and d.class_id=c.id
 where h.id=target_history and h.revoked_at is null and h.granted_by is not null and isfinite(h.effective_date)
 and nullif(btrim(p.full_name),'') is not null and nullif(btrim(c.name),'') is not null
 and nullif(btrim(d.name),'') is not null and nullif(btrim(public.get_membership_title_name(c.id,h.title_level)),'') is not null;
$$;
create function community_private.title_source_current(target_post uuid) returns boolean
language sql stable security definer set search_path=pg_catalog as $$
 select not exists(select from community_private.title_links where post_id=target_post)
 or exists(select from community_private.title_links l join public.announcements a on a.id=l.post_id
 where l.post_id=target_post and not l.retracted and l.manifest=community_private.title_manifest(l.history_id,l.dojo_id)
 and a.title='Official Title Award' and a.class_id=l.class_id
 and a.message=(l.manifest->>'name')||' has been awarded '||(l.manifest->>'title_name')||' in '||(l.manifest->>'class_name')||'.');
$$;

create function community_private.publish_captured_title(target_history uuid) returns void
language plpgsql security definer set search_path=pg_catalog as $$
declare item community_private.title_links%rowtype;post uuid;begin
 perform singleton from community_private.live_title_settings where singleton and enabled for share;
 if not found then return;end if;
 select * into item from community_private.title_links where history_id=target_history;
 if not found or item.post_id is not null or item.retracted then return;end if;
 -- Stabilize mutable factual sources before taking the link lock. Source AFTER
 -- triggers take their source row first, then the link, then the wall post.
 perform id from public.profiles where id=item.member_id for share;
 perform id from public.classes where id=item.class_id for share;
 perform id from public.dojos where id=item.dojo_id for share;
 perform id from public.membership_title_history where id=target_history for share;
 select * into item from community_private.title_links where history_id=target_history for update;
 if item.post_id is not null or item.retracted or item.manifest is distinct from community_private.title_manifest(target_history,item.dojo_id)
 or (item.manifest->>'event_date')::date>(clock_timestamp() at time zone 'Asia/Jakarta')::date then return;end if;
 -- A future award whose recipient moved needs explicit scope review, not a
 -- silent post to either the old or the new dojo.
 if not exists(select from public.class_memberships m join public.profiles p on p.id=m.user_id
  join public.classes c on c.id=m.class_id join public.dojos d on d.id=m.dojo_id
  where m.id=item.membership_id and m.dojo_id=item.dojo_id and m.status::text='active'
  and p.account_status::text='active' and p.date_of_passing is null and c.is_active and d.active) then return;end if;
 insert into public.announcements(title,message,class_id,published,created_by,announcement_type)
 values('Official Title Award',(item.manifest->>'name')||' has been awarded '||(item.manifest->>'title_name')||' in '||(item.manifest->>'class_name')||'.',
 item.class_id,false,(item.manifest->>'granted_by')::uuid,'general') returning id into post;
 insert into community_private.posts(announcement_id,event_date,historical)
 values(post,(item.manifest->>'event_date')::date,(item.manifest->>'event_date')::date<(clock_timestamp() at time zone 'Asia/Jakarta')::date);
 insert into community_private.sources(source_key,post_id,revision) values('title:'||target_history::text,post,1);
 insert into community_private.scopes(post_id,class_id,dojo_id) values(post,item.class_id,item.dojo_id);
 insert into community_private.tags(post_id,member_id) values(post,item.member_id);
 update community_private.title_links set post_id=post,revision=revision+1 where history_id=target_history returning * into item;
 insert into community_private.title_link_audit values(target_history,item.revision,'published',clock_timestamp());
 insert into public.announcement_recipient_classes values(post,item.class_id);
 update public.announcements set published=true where id=post;
end$$;

create function community_private.capture_live_title(target_history uuid) returns void
language plpgsql security definer set search_path=pg_catalog as $$
declare facts jsonb;scope_id uuid;begin
 perform singleton from community_private.live_title_settings where singleton and enabled for share;
 if not found or exists(select from community_private.title_links where history_id=target_history) then return;end if;
 select m.dojo_id into scope_id from public.membership_title_history h join public.class_memberships m on m.id=h.membership_id
 where h.id=target_history and h.created_at=transaction_timestamp() and h.granted_by=auth.uid()
 and h.revoked_at is null and h.effective_date>=(clock_timestamp() at time zone 'Asia/Jakarta')::date
 and coalesce(public.is_active_super_admin(auth.uid()),false);
 if scope_id is null then return;end if;
 perform p.id from public.profiles p join public.class_memberships m on m.user_id=p.id
  join public.membership_title_history h on h.membership_id=m.id where h.id=target_history for share of p;
 perform c.id from public.classes c join public.class_memberships m on m.class_id=c.id
  join public.membership_title_history h on h.membership_id=m.id where h.id=target_history for share of c;
 perform id from public.dojos where id=scope_id for share;
 facts:=community_private.title_manifest(target_history,scope_id);if facts is null then return;end if;
 insert into community_private.title_links(history_id,membership_id,member_id,class_id,dojo_id,manifest)
 values(target_history,(facts->>'membership_id')::uuid,(facts->>'member_id')::uuid,(facts->>'class_id')::uuid,scope_id,facts);
 insert into community_private.title_link_audit values(target_history,1,'captured',clock_timestamp());
 perform community_private.publish_captured_title(target_history);
end$$;
create function community_private.reconcile_live_title_mutation() returns trigger
language plpgsql security definer set search_path=pg_catalog as $$
declare candidate record;changed community_private.title_links%rowtype;begin
 for candidate in select l.history_id from community_private.title_links l where not l.retracted and (
  (tg_table_name='membership_title_history' and l.history_id=old.id)
  or (tg_table_name='class_memberships' and l.membership_id=old.id)
  or (tg_table_name='profiles' and l.member_id=old.id)
  or (tg_table_name='classes' and l.class_id=old.id)
  or (tg_table_name='dojos' and l.dojo_id=old.id)
  or (tg_table_name='announcements' and l.post_id=old.id)) order by l.history_id
 loop
  update community_private.title_links l set retracted=true,revision=revision+1
  where l.history_id=candidate.history_id and not l.retracted and
   (l.manifest is distinct from community_private.title_manifest(l.history_id,l.dojo_id)
    or (l.post_id is not null and not community_private.title_source_current(l.post_id))) returning * into changed;
  if found then
   update community_private.posts set retracted=true,source_revision=source_revision+1 where announcement_id=changed.post_id;
   update community_private.sources set revoked=true,revision=revision+1 where post_id=changed.post_id;
   insert into community_private.title_link_audit values(changed.history_id,changed.revision,'retracted',clock_timestamp());
  end if;
 end loop;return null;
end$$;
do $$declare t text;begin foreach t in array array['membership_title_history','class_memberships','profiles','classes','dojos','announcements'] loop
 execute format('create trigger community_title_changed after update or delete on public.%I for each row execute function community_private.reconcile_live_title_mutation()',t);
end loop;end$$;
create function community_private.reject_live_title_email() returns trigger
language plpgsql security definer set search_path=pg_catalog as $$begin
 if new.reference_type='announcement' and exists(select from community_private.title_links where post_id=new.reference_id) then
 raise exception using errcode='23514',message='Live title wall email is disabled';end if;return new;
end$$;
create trigger community_title_no_email before insert or update on public.email_outbox for each row execute function community_private.reject_live_title_email();
create function pg_temp.patch_live_title(signature text,marker text,replacement text) returns void
language plpgsql as $$declare definition text;begin
 definition:=replace(pg_get_functiondef(signature::regprocedure),E'\r\n',E'\n');
 if cardinality(string_to_array(definition,marker))<>2 then raise exception 'Title source marker changed: %',signature;end if;
 execute replace(definition,marker,replacement);
end$$;
select pg_temp.patch_live_title('community_private.can_read(uuid)',
 'where p.announcement_id=target_post and not p.retracted and a.published',
 'where p.announcement_id=target_post and not p.retracted and a.published and community_private.title_source_current(target_post)');
select pg_temp.patch_live_title('community_private.notify_wall_published(uuid)',E'begin\n',
 E'begin\n if exists(select from community_private.title_links where post_id=target_post) then return 0;end if;\n');
do $$begin
 if (select encode(sha256(convert_to(replace(prosrc,E'\r\n',E'\n'),'UTF8')),'hex') from pg_proc
 where oid='public.grant_membership_title(uuid,integer,date)'::regprocedure)<>'69bc7e1205a99814ebca186be9571f76f3541ba3b8b32b52cdf8b9615cb89ad4' then
 raise exception 'Review changed title grant writer before wall integration';end if;
end$$;
select pg_temp.patch_live_title('public.grant_membership_title(uuid,integer,date)',
 '  return history_id;',E'  perform community_private.capture_live_title(history_id);\n  return history_id;');
-- The canonical revoke writer previously locked history/post before updating the
-- recipient membership. Reactions take membership then post; serialize the
-- writer on that same membership first, before it can retract the post.
-- NO KEY UPDATE preserves safe foreign-key reads by concurrent publication.
do $$begin
 if (select encode(sha256(convert_to(replace(prosrc,E'\r\n',E'\n'),'UTF8')),'hex') from pg_proc
 where oid='public.revoke_membership_title(uuid,text)'::regprocedure)<>'909925804c95704fbb28dcf96ab4802977e891b9cc532d22e3e830099345e213' then
 raise exception 'Review changed title revoke writer before wall integration';end if;
end$$;
select pg_temp.patch_live_title('public.revoke_membership_title(uuid,text)',
 '  history_row public.membership_title_history;',
 E'  history_row public.membership_title_history;\n  locked_membership uuid;');
select pg_temp.patch_live_title('public.revoke_membership_title(uuid,text)',
 E'  select *\n  into history_row',
 E'  select membership_id into locked_membership from public.membership_title_history where id=target_history_id;\n  perform id from public.class_memberships where id=locked_membership for no key update;\n\n  select *\n  into history_row');
select pg_temp.patch_live_title('public.revoke_membership_title(uuid,text)',
 '  if history_row.revoked_at is not null then',
 E'  if history_row.membership_id is distinct from locked_membership then\n    raise exception using errcode=''40001'',message=''Title membership changed; retry'';\n  end if;\n\n  if history_row.revoked_at is not null then');
revoke all on function community_private.title_manifest(uuid,uuid),community_private.title_source_current(uuid),community_private.publish_captured_title(uuid),community_private.capture_live_title(uuid),community_private.reconcile_live_title_mutation(),community_private.reject_live_title_email() from public,anon,authenticated,service_role;
commit;
