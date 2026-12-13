-- LOCAL CANDIDATE. Explicit source-linked administrator publication only.
-- No instructor grant, enrollment, automatic toggle hook, delivery or activation.
begin;
create table community_private.instructor_publication_settings(
 singleton boolean primary key default true check(singleton),enabled boolean not null default false);
insert into community_private.instructor_publication_settings values(true,false);
create table community_private.instructor_publications(
 occurrence_id uuid primary key references instructor_private.audit(id),
 actor_id uuid not null references public.profiles(id),request_id uuid not null,
 post_id uuid not null unique references community_private.posts(announcement_id),
 member_id uuid not null references public.profiles(id),class_id uuid not null references public.classes(id),
 member_name text not null,class_name text not null,payload jsonb not null,
 recorded_at timestamptz not null default clock_timestamp(),unique(actor_id,request_id));
alter table community_private.instructor_publication_settings enable row level security;
alter table community_private.instructor_publication_settings force row level security;
alter table community_private.instructor_publications enable row level security;
alter table community_private.instructor_publications force row level security;
revoke all on community_private.instructor_publication_settings,community_private.instructor_publications from public,anon,authenticated,service_role;
create trigger instructor_publication_immutable before update or delete on community_private.instructor_publications
 for each row execute function community_private.immutable_audit();
create table community_private.instructor_publication_revisions(
 post_id uuid not null references community_private.instructor_publications(post_id),
 revision integer not null check(revision>0),actor_id uuid not null references public.profiles(id),
 request_id uuid not null,payload jsonb not null,member_name text not null,class_name text not null,
 retracted boolean not null,recorded_at timestamptz not null default clock_timestamp(),
 primary key(post_id,revision),unique(actor_id,request_id));
alter table community_private.instructor_publication_revisions enable row level security;
alter table community_private.instructor_publication_revisions force row level security;
revoke all on community_private.instructor_publication_revisions from public,anon,authenticated,service_role;
create trigger instructor_revision_immutable before update or delete on community_private.instructor_publication_revisions
 for each row execute function community_private.immutable_audit();

create function community_private.instructor_publication_current(target_post uuid) returns boolean
language sql stable security definer set search_path=pg_catalog as $$
 select not exists(select from community_private.instructor_publications where post_id=target_post)
 or exists(select from community_private.instructor_publications l
 join instructor_private.audit h on h.id=l.occurrence_id and h.member_id=l.member_id and h.class_id=l.class_id and h.new_active and not h.previous_active
 join public.profiles p on p.id=l.member_id join public.classes c on c.id=l.class_id
 join public.announcements a on a.id=l.post_id
 join community_private.posts wp on wp.announcement_id=l.post_id
 join community_private.instructor_publication_revisions r on r.post_id=l.post_id and r.revision=wp.source_revision
 where l.post_id=target_post and p.full_name=r.member_name and c.name=r.class_name
 and (public.is_active_super_admin(auth.uid()) or (p.account_status::text='active' and p.date_of_passing is null))
 and r.retracted=wp.retracted and r.payload->>'date'=wp.event_date::text and wp.event_time is null
 and r.payload->'scopes'=(select jsonb_agg(jsonb_build_object('classId',s.class_id,'dojoId',s.dojo_id) order by s.class_id,s.dojo_id) from community_private.scopes s where s.post_id=l.post_id)
 and exists(select from community_private.sources s where s.source_key='instructor-appointment:'||l.occurrence_id::text and s.post_id=l.post_id and s.revision=r.revision and s.revoked=r.retracted)
 and a.title='Instructor Appointment' and a.class_id=l.class_id
 and a.message=r.member_name||' was appointed as an instructor for '||r.class_name||'.');
$$;

-- Administrator-only editor state; never returns the private evidence note.
-- Kept separate from feed readers so a hidden/retracted post remains repairable.
create function public.get_wall_instructor_publication(source_occurrence uuid) returns jsonb
language plpgsql stable security definer set search_path=pg_catalog as $$
declare l community_private.instructor_publications%rowtype;begin
 if auth.uid() is null or not coalesce(public.is_active_app_user(auth.uid()),false) then raise exception using errcode='42501',message='Account unavailable';end if;
 select * into l from community_private.instructor_publications where occurrence_id=source_occurrence;
 if not found then return null;end if;
 if not community_private.can_moderate(l.post_id) or (not coalesce(public.is_active_super_admin(auth.uid()),false) and not exists(select from public.profiles where id=l.member_id and account_status::text='active' and date_of_passing is null)) then
  raise exception using errcode='42501',message='Appointment post unavailable';end if;
 return (select jsonb_build_object('postId',p.announcement_id,'revision',p.source_revision,'retracted',p.retracted,'date',p.event_date,
  'scopes',(select jsonb_agg(jsonb_build_object('classId',s.class_id,'dojoId',s.dojo_id) order by s.class_id,s.dojo_id) from community_private.scopes s where s.post_id=p.announcement_id))
  from community_private.posts p where p.announcement_id=l.post_id);
end$$;

create function public.publish_wall_instructor_appointment(request_id uuid,source_occurrence uuid,
 original_date date,source_note text,selected_scopes jsonb) returns jsonb
language plpgsql security definer set search_path=pg_catalog as $$
declare actor uuid:=auth.uid();h instructor_private.audit%rowtype;prior community_private.instructor_publications%rowtype;
 normalized jsonb;payload jsonb;post uuid;member_name text;class_name text;scope record;
 today date:=(clock_timestamp() at time zone 'Asia/Jakarta')::date;
begin
 if actor is null or not coalesce(public.is_active_app_user(actor),false) then
  raise exception using errcode='42501',message='Account unavailable';end if;
 perform singleton from community_private.instructor_publication_settings where singleton and enabled for share;
 if not found then raise exception using errcode='55000',message='Appointment publishing is unavailable';end if;
 if request_id is null or source_occurrence is null or original_date is null or not isfinite(original_date)
  or original_date<date '0001-01-01' or original_date>today or source_note is null or length(btrim(source_note)) not between 1 and 1000
  or source_note~'[[:cntrl:]]' then raise exception using errcode='22023',message='Confirm the original appointment date and its source';end if;
 select * into h from instructor_private.audit where id=source_occurrence and new_active and not previous_active;
 if not found then raise exception using errcode='22023',message='Recorded appointment unavailable';end if;
 -- Serialize request IDs without upgrading identity locks. Shared profile locks
 -- preserve eligibility while remaining compatible with actor-first admin writers.
 perform pg_advisory_xact_lock(hashtextextended('community-instructor-author:'||actor::text,0));
 perform id from public.profiles where id in(actor,h.member_id) order by id for share;
 perform user_id from public.dojo_admin_assignments where user_id=actor order by class_id,dojo_id for share;
 perform id from instructor_private.audit where id=source_occurrence for update;
 perform public.get_wall_tag_candidates(selected_scopes,'',null,1);
 if not coalesce(public.is_active_super_admin(actor),false) and not exists(select from public.profiles
  where id=h.member_id and account_status::text='active' and date_of_passing is null) then
  raise exception using errcode='42501',message='Appointment subject unavailable';end if;
 select jsonb_agg(jsonb_build_object('classId',x.class_id,'dojoId',x.dojo_id) order by x.class_id,x.dojo_id)
 into normalized from(select distinct (s->>'classId')::uuid class_id,(s->>'dojoId')::uuid dojo_id from jsonb_array_elements(selected_scopes)s)x;
 if exists(select from jsonb_array_elements(normalized)s where (s->>'classId')::uuid<>h.class_id) then
  raise exception using errcode='22023',message='Posting scopes must belong to the appointment class';end if;
 perform id from public.classes where id=h.class_id for share;
 for scope in select (s->>'dojoId')::uuid id from jsonb_array_elements(normalized)s order by (s->>'dojoId')::uuid loop
  perform id from public.dojos where id=scope.id and class_id=h.class_id for share;
  if not found then raise exception using errcode='40001',message='Posting scope changed';end if;
 end loop;
 select p.full_name,c.name into member_name,class_name from public.profiles p cross join public.classes c where p.id=h.member_id and c.id=h.class_id;
 payload:=jsonb_build_object('occurrence',source_occurrence,'date',original_date,'sourceNote',btrim(source_note),'scopes',normalized);
 select * into prior from community_private.instructor_publications l where l.actor_id=actor and l.request_id=publish_wall_instructor_appointment.request_id;
 if found then
  if prior.payload is distinct from payload or exists(select from community_private.posts where announcement_id=prior.post_id and source_revision<>1) or public.get_wall_post(prior.post_id) is null then
   raise exception using errcode='40001',message='Saved appointment differs; review the wall';end if;
  return public.get_wall_post(prior.post_id);
 end if;
 if exists(select from community_private.instructor_publications where occurrence_id=source_occurrence) then
  raise exception using errcode='40001',message='This appointment already has a wall post';end if;
 insert into public.announcements(title,message,class_id,created_by,published,announcement_type)
 values('Instructor Appointment',member_name||' was appointed as an instructor for '||class_name||'.',h.class_id,actor,false,'general') returning id into post;
 insert into community_private.posts(announcement_id,event_date,historical) values(post,original_date,original_date<today);
 insert into community_private.scopes select post,(s->>'classId')::uuid,(s->>'dojoId')::uuid from jsonb_array_elements(normalized)s;
 insert into community_private.tags values(post,h.member_id);
 insert into community_private.sources values('instructor-appointment:'||source_occurrence::text,post,1,false);
 insert into community_private.instructor_publications(occurrence_id,actor_id,request_id,post_id,member_id,class_id,member_name,class_name,payload)
 values(source_occurrence,actor,request_id,post,h.member_id,h.class_id,member_name,class_name,payload);
 insert into community_private.instructor_publication_revisions values(post,1,actor,request_id,payload,member_name,class_name,false,clock_timestamp());
 insert into public.announcement_recipient_classes values(post,h.class_id);
 update public.announcements set published=true where id=post;
 return public.get_wall_post(post);
end$$;

-- Corrections keep the same post and source identity. Every revision is immutable.
-- Authorize both the existing and proposed scope; hidden/retracted posts can be repaired.
create function public.revise_wall_instructor_appointment(target_post uuid,expected_revision integer,
 request_id uuid,original_date date,source_note text,selected_scopes jsonb,retract boolean default false) returns jsonb
language plpgsql security definer set search_path=pg_catalog as $$
declare actor uuid:=auth.uid();link community_private.instructor_publications%rowtype;
 prior community_private.instructor_publication_revisions%rowtype;p community_private.posts%rowtype;
 normalized jsonb;payload jsonb;member_name text;class_name text;scope record;
 today date:=(clock_timestamp() at time zone 'Asia/Jakarta')::date;
begin
 if actor is null or not coalesce(public.is_active_app_user(actor),false) then raise exception using errcode='42501',message='Account unavailable';end if;
 perform singleton from community_private.instructor_publication_settings where singleton and enabled for share;
 if not found then raise exception using errcode='55000',message='Appointment publishing is unavailable';end if;
 if request_id is null or expected_revision is null or expected_revision<1 or retract is null
  or original_date is null or not isfinite(original_date) or original_date<date '0001-01-01' or original_date>today
  or source_note is null or length(btrim(source_note)) not between 1 and 1000 or source_note~'[[:cntrl:]]' then
  raise exception using errcode='22023',message='Confirm the corrected appointment date and its source';end if;
 select * into link from community_private.instructor_publications where post_id=target_post;
 if not found then raise exception using errcode='42501',message='Appointment post unavailable';end if;
 perform pg_advisory_xact_lock(hashtextextended('community-instructor-author:'||actor::text,0));
 perform id from public.profiles where id in(actor,link.member_id) order by id for share;
 perform user_id from public.dojo_admin_assignments where user_id=actor order by class_id,dojo_id for share;
 perform public.get_wall_tag_candidates(selected_scopes,'',null,1);
 if not community_private.can_moderate(target_post) or (not public.is_active_super_admin(actor) and not exists(select from public.profiles where id=link.member_id and account_status::text='active' and date_of_passing is null)) then
  raise exception using errcode='42501',message='Appointment post unavailable';end if;
 select jsonb_agg(jsonb_build_object('classId',x.class_id,'dojoId',x.dojo_id) order by x.class_id,x.dojo_id)
 into normalized from(select distinct (s->>'classId')::uuid class_id,(s->>'dojoId')::uuid dojo_id from jsonb_array_elements(selected_scopes)s)x;
 if exists(select from jsonb_array_elements(normalized)s where (s->>'classId')::uuid<>link.class_id) then raise exception using errcode='22023',message='Posting scopes must belong to the appointment class';end if;
 perform id from public.classes where id=link.class_id for share;
 for scope in select (s->>'dojoId')::uuid id from jsonb_array_elements(normalized)s order by (s->>'dojoId')::uuid loop
  perform id from public.dojos where id=scope.id and class_id=link.class_id for share;
  if not found then raise exception using errcode='40001',message='Posting scope changed';end if;
 end loop;
 select * into strict p from community_private.posts where announcement_id=target_post for update;
 -- Recheck old scope after locking the post: another correction may have moved it.
 if not community_private.can_moderate(target_post) then raise exception using errcode='42501',message='Appointment scope changed';end if;
 select pr.full_name,c.name into member_name,class_name from public.profiles pr cross join public.classes c where pr.id=link.member_id and c.id=link.class_id;
 payload:=jsonb_build_object('occurrence',link.occurrence_id,'date',original_date,'sourceNote',btrim(source_note),'scopes',normalized,'retracted',retract,'expectedRevision',expected_revision);
 select * into prior from community_private.instructor_publication_revisions r where r.actor_id=actor and r.request_id=revise_wall_instructor_appointment.request_id;
 if found then
  if prior.post_id<>target_post or prior.payload is distinct from payload or prior.revision<>p.source_revision then raise exception using errcode='40001',message='Saved correction differs; refresh the wall';end if;
  return jsonb_build_object('postId',target_post,'revision',p.source_revision,'retracted',p.retracted,'post',public.get_wall_post(target_post));
 end if;
 if p.source_revision<>expected_revision then raise exception using errcode='40001',message='Appointment changed; refresh the wall';end if;
 insert into community_private.instructor_publication_revisions values(target_post,p.source_revision+1,actor,request_id,payload,member_name,class_name,retract,clock_timestamp());
 delete from community_private.scopes where post_id=target_post;
 insert into community_private.scopes select target_post,(s->>'classId')::uuid,(s->>'dojoId')::uuid from jsonb_array_elements(normalized)s;
 update community_private.posts set event_date=original_date,historical=historical or original_date<today,
  retracted=retract,source_revision=p.source_revision+1 where announcement_id=target_post;
 update community_private.sources set revision=p.source_revision+1,revoked=retract where source_key='instructor-appointment:'||link.occurrence_id::text;
 update public.announcements set title='Instructor Appointment',message=member_name||' was appointed as an instructor for '||class_name||'.' where id=target_post;
 return jsonb_build_object('postId',target_post,'revision',p.source_revision+1,'retracted',retract,'post',public.get_wall_post(target_post));
end$$;

create function community_private.reject_instructor_publication_email() returns trigger
language plpgsql security definer set search_path=pg_catalog as $$begin
 if new.reference_type='announcement' and exists(select from community_private.instructor_publications where post_id=new.reference_id) then
  raise exception using errcode='23514',message='Appointment wall email is disabled';end if;return new;
end$$;
create trigger community_instructor_no_email before insert or update on public.email_outbox
 for each row execute function community_private.reject_instructor_publication_email();
-- Compose with existing source guards, without widening any audience.
do $$declare definition text;marker text;begin
 marker:='where p.announcement_id=target_post and not p.retracted and a.published';
 definition:=pg_get_functiondef('community_private.can_read(uuid)'::regprocedure);
 if cardinality(string_to_array(definition,marker))<>2 then raise exception 'Review wall reader contract';end if;
 execute replace(definition,marker,marker||' and community_private.instructor_publication_current(target_post)');
 definition:=replace(pg_get_functiondef('community_private.notify_wall_published(uuid)'::regprocedure),E'\r\n',E'\n');
 marker:=E'begin\n';
 if cardinality(string_to_array(definition,marker))<>2 then raise exception 'Review notification contract';end if;
 execute replace(definition,marker,marker||E' if exists(select from community_private.instructor_publications where post_id=target_post) then return 0;end if;\n');
end$$;
revoke all on function community_private.instructor_publication_current(uuid),community_private.reject_instructor_publication_email(),
 public.publish_wall_instructor_appointment(uuid,uuid,date,text,jsonb),public.get_wall_instructor_publication(uuid),
 public.revise_wall_instructor_appointment(uuid,integer,uuid,date,text,jsonb,boolean) from public,anon,authenticated,service_role;
grant execute on function public.publish_wall_instructor_appointment(uuid,uuid,date,text,jsonb) to authenticated;
grant execute on function public.get_wall_instructor_publication(uuid) to authenticated;
grant execute on function public.revise_wall_instructor_appointment(uuid,integer,uuid,date,text,jsonb,boolean) to authenticated;
commit;
