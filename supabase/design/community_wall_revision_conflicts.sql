-- LOCAL CANDIDATE. Separate from frozen walls and four-media correction.
-- Generated from effective existing-schema definitions; preserves intervening patches.
-- Explicit application conflicts only; title legacy clauses remain untouched.
begin;
DO $guard$BEGIN
IF (select encode(extensions.digest(convert_to(prosrc,'UTF8'),'sha256'),'hex') from pg_proc where oid='public.revoke_membership_title(uuid, text)'::regprocedure) IS DISTINCT FROM 'de1bec5a79cd8d7dff2841a7f15e3361f4910124fbea1c465fbeb9d73268ddcf' THEN RAISE EXCEPTION 'Wall revision routine changed: public.revoke_membership_title';END IF;
IF (select encode(extensions.digest(convert_to(prosrc,'UTF8'),'sha256'),'hex') from pg_proc where oid='public.revise_wall_event_time(uuid, integer, date, time without time zone)'::regprocedure) IS DISTINCT FROM '99624dc14a8c5b13ce5b42fcf1b8b1f64cdb7e8af2f3537e3835cec38edfa032' THEN RAISE EXCEPTION 'Wall revision routine changed: public.revise_wall_event_time';END IF;
IF (select encode(extensions.digest(convert_to(prosrc,'UTF8'),'sha256'),'hex') from pg_proc where oid='public.save_wall_comment(uuid, uuid, integer, text)'::regprocedure) IS DISTINCT FROM '4145f7f7f7c9111f450dde3535a33444673e192ab640a03cf8562bd9810e72c9' THEN RAISE EXCEPTION 'Wall revision routine changed: public.save_wall_comment';END IF;
IF (select encode(extensions.digest(convert_to(prosrc,'UTF8'),'sha256'),'hex') from pg_proc where oid='public.delete_wall_comment(uuid, uuid, integer)'::regprocedure) IS DISTINCT FROM 'c21e86df771480d52035c8eaefb2cb13aea400fb2b334131446fd6a6816c9b8b' THEN RAISE EXCEPTION 'Wall revision routine changed: public.delete_wall_comment';END IF;
IF (select encode(extensions.digest(convert_to(prosrc,'UTF8'),'sha256'),'hex') from pg_proc where oid='public.save_my_wall_appearance(text, text, integer)'::regprocedure) IS DISTINCT FROM '356fa29b1de47afba9527a56638634ce962941810161db08297ac20ecfa8b2dd' THEN RAISE EXCEPTION 'Wall revision routine changed: public.save_my_wall_appearance';END IF;
IF (select encode(extensions.digest(convert_to(prosrc,'UTF8'),'sha256'),'hex') from pg_proc where oid='public.publish_wall_post(uuid, text, text, date, time without time zone, jsonb, uuid[], text[])'::regprocedure) IS DISTINCT FROM '14c3e57a37b77bca59cf2f5c3a2cb47095c8cc8482f30425c8ba650abcdea0d8' THEN RAISE EXCEPTION 'Wall revision routine changed: public.publish_wall_post';END IF;
IF (select encode(extensions.digest(convert_to(prosrc,'UTF8'),'sha256'),'hex') from pg_proc where oid='public.save_my_wall_preferences(boolean, integer)'::regprocedure) IS DISTINCT FROM 'e66a7ce0720ca8204cada333103981d4ca7cd3921657047addb3ebb9c16ecf6c' THEN RAISE EXCEPTION 'Wall revision routine changed: public.save_my_wall_preferences';END IF;
IF (select encode(extensions.digest(convert_to(prosrc,'UTF8'),'sha256'),'hex') from pg_proc where oid='community_private.verify_original_join_source(uuid, integer, jsonb)'::regprocedure) IS DISTINCT FROM 'fb7648671c8b52935fbb565a15029bcbcf312ea75f989c435709b29c6f21bad9' THEN RAISE EXCEPTION 'Wall revision routine changed: community_private.verify_original_join_source';END IF;
IF (select encode(extensions.digest(convert_to(prosrc,'UTF8'),'sha256'),'hex') from pg_proc where oid='community_private.verify_dojo_establishment_source(uuid, uuid[], date, text, integer, jsonb)'::regprocedure) IS DISTINCT FROM '667c036d9d28ffab15dc8f453d64482017858c8d7947de79e03370ac392790f2' THEN RAISE EXCEPTION 'Wall revision routine changed: community_private.verify_dojo_establishment_source';END IF;
IF (select encode(extensions.digest(convert_to(prosrc,'UTF8'),'sha256'),'hex') from pg_proc where oid='community_private.publish_due_member_celebration(uuid, text)'::regprocedure) IS DISTINCT FROM '6bedb0db223871735fc391c73482f16e9ea746304b79b93f0e61937f9c5544e2' THEN RAISE EXCEPTION 'Wall revision routine changed: community_private.publish_due_member_celebration';END IF;
IF (select encode(extensions.digest(convert_to(prosrc,'UTF8'),'sha256'),'hex') from pg_proc where oid='community_private.publish_due_dojo_celebration(uuid)'::regprocedure) IS DISTINCT FROM 'f3b59db76bd615c88b491c09d9ca33bbfe87b2aa815eade55a2b54a9bbd71931' THEN RAISE EXCEPTION 'Wall revision routine changed: community_private.publish_due_dojo_celebration';END IF;
IF (select encode(extensions.digest(convert_to(prosrc,'UTF8'),'sha256'),'hex') from pg_proc where oid='community_private.bind_wall_email_review(uuid, uuid, uuid, integer)'::regprocedure) IS DISTINCT FROM 'a68c7e776a2f70b2493d09a9c91f2e41c8c1a30bbb4f850b1d5a4648a73d3f64' THEN RAISE EXCEPTION 'Wall revision routine changed: community_private.bind_wall_email_review';END IF;
IF (select encode(extensions.digest(convert_to(prosrc,'UTF8'),'sha256'),'hex') from pg_proc where oid='public.save_my_wall_email_preference(boolean, integer)'::regprocedure) IS DISTINCT FROM 'e3ab7ea26b4617e64d05d49515e403730f30ce81bb810c2191b57cc5767a46f4' THEN RAISE EXCEPTION 'Wall revision routine changed: public.save_my_wall_email_preference';END IF;
IF (select encode(extensions.digest(convert_to(prosrc,'UTF8'),'sha256'),'hex') from pg_proc where oid='community_private.bind_consented_wall_email_review(uuid, uuid, uuid, integer, integer)'::regprocedure) IS DISTINCT FROM '274c143b356caa4fb76080778c49a42ae2695f1b7690e211a4eb42f4a650c8a1' THEN RAISE EXCEPTION 'Wall revision routine changed: community_private.bind_consented_wall_email_review';END IF;
IF (select encode(extensions.digest(convert_to(prosrc,'UTF8'),'sha256'),'hex') from pg_proc where oid='community_private.quarantine_wall_photo(text, timestamp with time zone, uuid, jsonb, text)'::regprocedure) IS DISTINCT FROM '4eb74711543d2d82ea2485fdd65f2c6d97c592a6e26d13297765ebc1bdd1c59d' THEN RAISE EXCEPTION 'Wall revision routine changed: community_private.quarantine_wall_photo';END IF;
IF (select encode(extensions.digest(convert_to(prosrc,'UTF8'),'sha256'),'hex') from pg_proc where oid='public.publish_wall_instructor_appointment(uuid, uuid, date, text, jsonb)'::regprocedure) IS DISTINCT FROM 'f3014b66d67c1b6c017bdd728caa14bb915b1ac208b09bacb1b8d75271f285ec' THEN RAISE EXCEPTION 'Wall revision routine changed: public.publish_wall_instructor_appointment';END IF;
IF (select encode(extensions.digest(convert_to(prosrc,'UTF8'),'sha256'),'hex') from pg_proc where oid='public.revise_wall_instructor_appointment(uuid, integer, uuid, date, text, jsonb, boolean)'::regprocedure) IS DISTINCT FROM 'a45bc212241bbe518210cc224d7c9446ec045c9a66df06b8f5f88ef45d2b5a83' THEN RAISE EXCEPTION 'Wall revision routine changed: public.revise_wall_instructor_appointment';END IF;
IF (select encode(extensions.digest(convert_to(prosrc,'UTF8'),'sha256'),'hex') from pg_proc where oid='community_private.quarantine_wallpaper(text, timestamp with time zone, uuid, jsonb, text)'::regprocedure) IS DISTINCT FROM '47f0bc2fe18401450ad7d449a777671af84775e2ee682818558912123d51e785' THEN RAISE EXCEPTION 'Wall revision routine changed: community_private.quarantine_wallpaper';END IF;
IF (select encode(extensions.digest(convert_to(prosrc,'UTF8'),'sha256'),'hex') from pg_proc where oid='public.get_dojo_anniversary_details(uuid[])'::regprocedure) IS DISTINCT FROM 'd884ab2f02807c63d8f59df55162de396b7c699820a454c4f2737b17b9d5f5ff' THEN RAISE EXCEPTION 'Wall revision routine changed: public.get_dojo_anniversary_details';END IF;
IF (select encode(extensions.digest(convert_to(prosrc,'UTF8'),'sha256'),'hex') from pg_proc where oid='public.save_dojo_anniversary_details(uuid[], uuid, integer, jsonb, date, text)'::regprocedure) IS DISTINCT FROM '6d9cf36a553bceda546616ac57d2a220e0b11daf47bef539594e9c17ad81af1d' THEN RAISE EXCEPTION 'Wall revision routine changed: public.save_dojo_anniversary_details';END IF;
END$guard$;
CREATE OR REPLACE FUNCTION public.revoke_membership_title(target_history_id uuid, revoke_reason_value text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  history_row public.membership_title_history;
  locked_membership uuid;

  previous_title_level integer;
begin

  if auth.uid() is null then
    raise exception
      'Not authenticated';
  end if;


  if not public.is_super_admin() then
    raise exception
      'Only Super Admin can revoke titles';
  end if;


  if nullif(
    trim(
      revoke_reason_value
    ),
    ''
  ) is null then
    raise exception
      'Revoke reason is required';
  end if;


  select membership_id into locked_membership from public.membership_title_history where id=target_history_id;
  perform id from public.class_memberships where id=locked_membership for no key update;

  select *
  into history_row
  from public.membership_title_history
  where id =
    target_history_id
  for update;


  if not found then
    raise exception
      'Title history record not found';
  end if;


  if history_row.membership_id is distinct from locked_membership then
    raise exception using errcode='PT409',message='Title membership changed; retry';
  end if;

  if history_row.revoked_at is not null then
    raise exception
      'This title record is already revoked';
  end if;


  /*
   * Mark history as revoked.
   */

  update public.membership_title_history
  set
    revoked_at =
      now(),

    revoked_by =
      auth.uid(),

    revoke_reason =
      trim(
        revoke_reason_value
      )

  where id =
    target_history_id;


  /*
   * Find the most recent valid previous title.
   */

  select
    h.title_level

  into
    previous_title_level

  from public.membership_title_history h

  where
    h.membership_id =
      history_row.membership_id

    and h.revoked_at is null

    and h.id <>
      target_history_id

  order by
    h.effective_date desc,
    h.created_at desc

  limit 1;


  /*
   * Restore previous title or clear it.
   */

  update public.class_memberships
  set
    title_level =
      previous_title_level

  where id =
    history_row.membership_id;

end;
$function$
;
CREATE OR REPLACE FUNCTION public.revise_wall_event_time(target_post uuid, expected_revision integer, new_date date, new_time time without time zone DEFAULT NULL::time without time zone)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog'
AS $function$
declare p community_private.posts%rowtype;local_now timestamp:=clock_timestamp() at time zone 'Asia/Jakarta';
begin
 perform community_private.lock_context(target_post);
 if not community_private.can_moderate(target_post) then raise exception using errcode='42501',message='Assigned Dojo Admin or Super Admin required';end if;
 select * into strict p from community_private.posts where announcement_id=target_post;
 if exists(select from community_private.sources s where s.post_id=target_post) then
  raise exception using errcode='42501',message='Correct the official source record instead';end if;
 if expected_revision is null or expected_revision<>p.source_revision then raise exception using errcode='PT409',message='Post changed; refresh first';end if;
 if new_date is null or not isfinite(new_date) or new_date<date '0001-01-01' or new_date>local_now::date
  or (new_time is not null and new_date+new_time>local_now) then
  raise exception using errcode='22023',message='Enter the actual event date and an optional past time';end if;
 if new_date=p.event_date and new_time is not distinct from p.event_time then return public.get_wall_post(target_post);end if;
 insert into community_private.event_date_audit(post_id,actor_id,previous_date,previous_time,new_date,new_time,revision)
  values(target_post,auth.uid(),p.event_date,p.event_time,new_date,new_time,p.source_revision+1);
 update community_private.posts set event_date=new_date,event_time=new_time,source_revision=p.source_revision+1,
  historical=p.historical or new_date<local_now::date or (new_time is not null and new_date+new_time<local_now)
  where announcement_id=target_post;
 return public.get_wall_post(target_post);
end$function$
;
CREATE OR REPLACE FUNCTION public.save_wall_comment(target_post uuid, comment_id uuid, expected_version integer, comment_body text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog'
AS $function$
declare c community_private.comments%rowtype; cleaned text:=btrim(comment_body);
begin
 perform community_private.lock_context(target_post);
 if not community_private.can_comment(target_post) then raise exception using errcode='42501',message='Active membership required';end if;
 if cleaned is null or length(cleaned) not between 1 and 2000 or expected_version is null then
  raise exception using errcode='22023',message='Enter a comment of 1 to 2000 characters';end if;
 if comment_id is null or expected_version=0 then
  if expected_version<>0 then raise exception using errcode='PT409',message='Refresh comments';end if;
  -- A browser-generated UUID makes a retry of the same creation idempotent.
  if comment_id is not null then
   select * into c from community_private.comments x where x.id=comment_id;
   if found then
    if c.member_id<>auth.uid() or c.post_id<>target_post then raise exception using errcode='42501',message='Comment unavailable';end if;
    if c.deleted or c.version<>1 or c.body<>cleaned then raise exception using errcode='PT409',message='Comment changed; refresh first';end if;
    return jsonb_build_object('id',c.id,'version',c.version,'body',c.body);
   end if;
  end if;
  insert into community_private.comments(id,post_id,member_id,body) values(coalesce(comment_id,gen_random_uuid()),target_post,auth.uid(),cleaned) returning * into c;
  insert into community_private.comment_audit(comment_id,actor_id,operation,new_body,version) values(c.id,auth.uid(),'create',cleaned,1);
 else
  select * into c from community_private.comments x where x.id=comment_id and x.post_id=target_post for update;
  if not found or c.member_id<>auth.uid() or c.deleted then raise exception using errcode='42501',message='Comment unavailable';end if;
  if c.version<>expected_version then raise exception using errcode='PT409',message='Comment changed; refresh first';end if;
  insert into community_private.comment_audit(comment_id,actor_id,operation,previous_body,new_body,version)
   values(c.id,auth.uid(),'edit',c.body,cleaned,c.version+1);
  update community_private.comments set body=cleaned,version=c.version+1,edited_at=clock_timestamp() where id=c.id returning * into c;
 end if;
 return jsonb_build_object('id',c.id,'version',c.version,'body',c.body);
end$function$
;
CREATE OR REPLACE FUNCTION public.delete_wall_comment(target_post uuid, comment_id uuid, expected_version integer)
 RETURNS boolean
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog'
AS $function$
declare c community_private.comments%rowtype;
begin
 perform community_private.lock_context(target_post);
 select * into c from community_private.comments x where x.id=comment_id and x.post_id=target_post for update;
 if not found or c.deleted or not (c.member_id=auth.uid() or community_private.can_moderate(target_post)) then
  raise exception using errcode='42501',message='Comment unavailable';end if;
 if expected_version is null or c.version<>expected_version then raise exception using errcode='PT409',message='Comment changed; refresh first';end if;
 insert into community_private.comment_audit(comment_id,actor_id,operation,previous_body,version)
  values(c.id,auth.uid(),case when c.member_id=auth.uid() then 'delete' else 'moderate' end,c.body,c.version+1);
 update community_private.comments set deleted=true,version=c.version+1,edited_at=clock_timestamp() where id=c.id;
 return true;
end$function$
;
CREATE OR REPLACE FUNCTION public.save_my_wall_appearance(chosen_theme text, chosen_background text, expected_version integer)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog'
AS $function$
declare existing community_private.appearances%rowtype; actor uuid:=auth.uid();
begin
 -- Profile lock serializes first-save races and blocks concurrent account revocation.
 perform 1 from public.profiles where id=actor for update;
 if not found or not coalesce(public.is_active_app_user(actor),false) then
  raise exception using errcode='42501',message='Account unavailable';end if;
 if chosen_theme is null or chosen_theme not in ('ink','ocean','forest','plum')
  or chosen_background is null or chosen_background not in ('plain','glow','dots','lines')
  or expected_version is null or expected_version<0 then
  raise exception using errcode='22023',message='Choose an available wall appearance';end if;
 select * into existing from community_private.appearances where member_id=actor for update;
 if coalesce(existing.version,0)<>expected_version then
  raise exception using errcode='PT409',message='Wall appearance changed; refresh first';end if;
 insert into community_private.appearances(member_id,theme,background,version)
 values(actor,chosen_theme,chosen_background,expected_version+1)
 on conflict(member_id) do update set theme=excluded.theme,background=excluded.background,
 version=excluded.version,updated_at=clock_timestamp();
 return jsonb_build_object('theme',chosen_theme,'background',chosen_background,'version',expected_version+1);
end$function$
;
CREATE OR REPLACE FUNCTION public.publish_wall_post(request_id uuid, post_title text, post_body text, event_date date, event_time time without time zone, selected_scopes jsonb, tagged_member_ids uuid[] DEFAULT '{}'::uuid[], photo_paths text[] DEFAULT '{}'::text[])
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog'
AS $function$
declare actor uuid:=auth.uid();school_now timestamp:=clock_timestamp() at time zone 'Asia/Jakarta';
 normalized_scopes jsonb;normalized_tags uuid[];payload jsonb;previous community_private.publication_requests%rowtype;
 new_post uuid;scope record;member_record uuid;historical boolean;photo text;photo_bytes bigint;total_photo_bytes bigint:=0;
begin
 if actor is null then raise exception using errcode='42501',message='Sign in required';end if;
 -- Serialize requests by author, including their first request; keep identity and
 -- assigned scopes stable until commit. No Auth account creation or role changes.
 perform p.id from public.profiles p where p.id=actor for update;
 if not coalesce(public.is_active_app_user(actor),false) then raise exception using errcode='42501',message='Account unavailable';end if;
 perform a.user_id from public.dojo_admin_assignments a where a.user_id=actor order by a.class_id,a.dojo_id for share;
 if request_id is null or length(btrim(post_title)) not between 1 and 200 or post_title is null
  or length(btrim(post_body)) not between 1 and 10000 or post_body is null
  or event_date is null or not isfinite(event_date) or event_date>school_now::date
  or (event_date=school_now::date and event_time>school_now::time)
  or selected_scopes is null or jsonb_typeof(selected_scopes)<>'array'
  or tagged_member_ids is null or coalesce(array_ndims(tagged_member_ids),1)<>1
  or cardinality(tagged_member_ids)>100 or array_position(tagged_member_ids,null) is not null
  or photo_paths is null or coalesce(array_ndims(photo_paths),1)<>1 or cardinality(photo_paths)>6
  or array_position(photo_paths,null) is not null then
  raise exception using errcode='22023',message='Invalid wall post';end if;
 if jsonb_array_length(selected_scopes) not between 1 and 20 then raise exception using errcode='22023',message='Select up to 20 dojos';end if;
 if exists(select from jsonb_array_elements(selected_scopes) s where jsonb_typeof(s)<>'object'
   or not (s ? 'classId' and s ? 'dojoId') or (s-'classId'-'dojoId')<>'{}'::jsonb
   or jsonb_typeof(s->'classId')<>'string' or jsonb_typeof(s->'dojoId')<>'string') then
  raise exception using errcode='22023',message='Invalid scope';end if;
 -- UUID casts reject arbitrary identifiers before any insert.
 select jsonb_agg(jsonb_build_object('classId',s.class_id,'dojoId',s.dojo_id) order by s.class_id,s.dojo_id)
 into normalized_scopes from (select distinct (x->>'classId')::uuid class_id,(x->>'dojoId')::uuid dojo_id from jsonb_array_elements(selected_scopes)x)s;
 select coalesce(array_agg(distinct x order by x),'{}'::uuid[]) into normalized_tags from unnest(tagged_member_ids)x;
 for scope in select (s->>'classId')::uuid class_id,(s->>'dojoId')::uuid dojo_id from jsonb_array_elements(normalized_scopes)s loop
  perform d.id from public.dojos d where d.id=scope.dojo_id and d.class_id=scope.class_id for share;
  if not found then raise exception using errcode='22023',message='Dojo does not belong to class';end if;
  if not coalesce(public.is_active_super_admin(actor),false) and not exists(
   select from public.dojo_admin_assignments a where a.user_id=actor and a.active and a.class_id=scope.class_id and a.dojo_id=scope.dojo_id) then
   raise exception using errcode='42501',message='Assigned Dojo Admin required for every selected dojo';end if;
 end loop;
 foreach member_record in array normalized_tags loop
  perform m.id from public.class_memberships m join jsonb_array_elements(normalized_scopes)s
   on m.class_id=(s->>'classId')::uuid and m.dojo_id=(s->>'dojoId')::uuid
   where m.user_id=member_record order by m.id for share of m;
  if not found then raise exception using errcode='42501',message='Tagged member is outside the selected dojos';end if;
 end loop;
 if (select count(distinct x) from unnest(photo_paths)x)<>cardinality(photo_paths) then raise exception using errcode='22023',message='Duplicate photo';end if;
 foreach photo in array photo_paths loop
  if photo !~ ('^'||actor::text||'/'||request_id::text||'/[0-9a-f]{64}\.jpg$') then
   raise exception using errcode='42501',message='Photo does not belong to this draft';end if;
  select (o.metadata->>'size')::bigint into photo_bytes from storage.objects o
   where o.bucket_id='wall-post-photos' and o.name=photo and o.metadata->>'mimetype'='image/jpeg'
   and (o.metadata->>'size')::bigint between 1 and 4194304 for share;
  if not found then raise exception using errcode='22023',message='Photo upload unavailable';end if;
  total_photo_bytes:=total_photo_bytes+photo_bytes;
 end loop;
 if total_photo_bytes>20971520 then raise exception using errcode='22023',message='Photos exceed 20 MiB';end if;
 payload:=jsonb_build_object('title',btrim(post_title),'body',btrim(post_body),'date',event_date,'time',event_time,'scopes',normalized_scopes,'tags',to_jsonb(normalized_tags),'photos',to_jsonb(photo_paths));
 select * into previous from community_private.publication_requests r where r.actor_id=actor and r.request_id=publish_wall_post.request_id;
 if found then
  if previous.payload<>payload then raise exception using errcode='PT409',message='Request already used; reload the wall';end if;
  if public.get_wall_post(previous.post_id) is null then raise exception using errcode='PT409',message='Post changed; reload the wall';end if;
  return public.get_wall_post(previous.post_id);
 end if;
 historical:=event_date<school_now::date or (event_time is not null and event_time<school_now::time);
 insert into public.announcements(title,message,class_id,created_by,published,announcement_type)
 values(btrim(post_title),btrim(post_body),null,actor,false,'general') returning id into new_post;
 insert into community_private.posts(announcement_id,event_date,event_time,historical) values(new_post,event_date,event_time,historical);
 insert into community_private.scopes select new_post,(s->>'classId')::uuid,(s->>'dojoId')::uuid from jsonb_array_elements(normalized_scopes)s;
 insert into public.announcement_recipient_classes(announcement_id,class_id) select distinct new_post,(s->>'classId')::uuid from jsonb_array_elements(normalized_scopes)s;
 insert into community_private.tags select new_post,x from unnest(normalized_tags)x;
 insert into community_private.post_images(post_id,position,object_path) select new_post,n::integer,x from unnest(photo_paths) with ordinality as photos(x,n);
 insert into community_private.publication_requests(actor_id,request_id,post_id,payload) values(actor,request_id,new_post,payload);
 update public.announcements set published=true where id=new_post;
 return public.get_wall_post(new_post);
end$function$
;
CREATE OR REPLACE FUNCTION public.save_my_wall_preferences(enable_birthday boolean, expected_version integer)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog'
AS $function$
declare actor uuid:=auth.uid();birth_date date;previous community_private.celebration_preferences%rowtype;
begin
 -- Serializes first saves and blocks concurrent DOB/account changes.
 select p.date_of_birth into birth_date from public.profiles p where p.id=actor for update;
 if not found or not coalesce(public.is_active_app_user(actor),false) then
  raise exception using errcode='42501',message='Account unavailable';end if;
 if enable_birthday is null or expected_version is null or expected_version<0 then
  raise exception using errcode='22023',message='Invalid celebration preference';end if;
 -- Stabilize membership/class eligibility while saving. Opt-out is always permitted.
 perform 1 from public.class_memberships m join public.classes c on c.id=m.class_id where m.user_id=actor for share of m,c;
 select * into previous from community_private.celebration_preferences where member_id=actor for update;
 if coalesce(previous.version,0)<>expected_version then
  raise exception using errcode='PT409',message='Preferences changed; reload first';end if;
 if enable_birthday and not community_private.can_enable_birthday(actor) then
  raise exception using errcode='42501',message='Birthday celebration consent is not available for this account';end if;
 -- A repeated confirmed value is a no-op, not a new consent/audit record.
 if previous.member_id is not null and previous.birthday_enabled=enable_birthday
  and (not enable_birthday or previous.consent_birth_date=birth_date) then
  return public.get_my_wall_preferences();end if;
 insert into community_private.celebration_preferences(member_id,birthday_enabled,consent_birth_date,version)
 values(actor,enable_birthday,case when enable_birthday then birth_date end,expected_version+1)
 on conflict(member_id) do update set birthday_enabled=excluded.birthday_enabled,consent_birth_date=excluded.consent_birth_date,
  version=excluded.version,updated_at=clock_timestamp();
 insert into community_private.celebration_preference_audit(member_id,actor_id,birthday_enabled,version)
 values(actor,actor,enable_birthday,expected_version+1);
 return public.get_my_wall_preferences();
end$function$
;
CREATE OR REPLACE FUNCTION community_private.verify_original_join_source(target_member uuid, expected_version integer, reviewed_evidence jsonb)
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog'
AS $function$
declare evidence jsonb;previous community_private.original_join_sources%rowtype;
begin
 if target_member is null or expected_version is null or expected_version<0 or reviewed_evidence is null then
  raise exception using errcode='22023',message='Member, version and reviewed evidence required';end if;
 -- The import evidence is immutable, but prevent concurrent inserts while pinning
 -- the complete source set. Owner-only offline operation, never a daily-job lock.
 lock table member_import_private.membership_joined_date_updates in share mode;
 perform 1 from public.profiles where id=target_member for update;
 if not found then raise exception using errcode='22023',message='Member not available';end if;
 perform m.id from public.class_memberships m where m.user_id=target_member order by m.id for share;
 select * into previous from community_private.original_join_sources where member_id=target_member for update;
 if coalesce(previous.version,0)<>expected_version then raise exception using errcode='PT409',message='Original join evidence changed';end if;
 evidence:=community_private.original_join_evidence(target_member);
 if evidence is null or evidence is distinct from reviewed_evidence then
  raise exception using errcode='22023',message='Consistent reviewed original joining-date evidence required';end if;
 if previous.evidence=evidence then return previous.version;end if;
 insert into community_private.original_join_sources(member_id,original_joined_date,evidence,version)
 values(target_member,(evidence->>'joined_date')::date,evidence,expected_version+1)
 on conflict(member_id) do update set original_joined_date=excluded.original_joined_date,evidence=excluded.evidence,
  version=excluded.version,verified_at=clock_timestamp();
 insert into community_private.original_join_source_audit(member_id,version,original_joined_date,evidence)
 values(target_member,expected_version+1,(evidence->>'joined_date')::date,evidence);
 return expected_version+1;
end$function$
;
CREATE OR REPLACE FUNCTION community_private.verify_dojo_establishment_source(target_source uuid, target_dojos uuid[], original_date date, evidence_reference text, expected_version integer, reviewed_scopes jsonb)
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog'
AS $function$
declare previous community_private.dojo_establishment_sources%rowtype;snapshot jsonb;
 clean_reference text:=btrim(evidence_reference);today date:=(clock_timestamp() at time zone 'Asia/Jakarta')::date;
begin
 if target_source is null or original_date is null or not isfinite(original_date)
  or original_date<date '0001-01-01' or original_date>today or expected_version is null or expected_version<0
  or clean_reference is null or length(clean_reference) not between 1 and 2048 or clean_reference~'[[:cntrl:]]'
  or reviewed_scopes is null then raise exception using errcode='22023',message='Valid original date, evidence reference, source, version and reviewed scopes required';end if;
 -- Freeze the exact catalog membership/name/activity snapshot during review.
 lock table public.classes,public.dojos in share mode;
 lock table community_private.dojo_establishment_sources in share row exclusive mode;
 snapshot:=community_private.dojo_establishment_scope_snapshot(target_dojos);
 if snapshot is null or snapshot is distinct from reviewed_scopes then
  raise exception using errcode='22023',message='Exact current dojo scope review required';end if;
 select * into previous from community_private.dojo_establishment_sources where source_id=target_source for update;
 if coalesce(previous.version,0)<>expected_version then raise exception using errcode='PT409',message='Dojo establishment source changed';end if;
 if exists(select from community_private.dojo_establishment_sources s
  cross join lateral jsonb_array_elements(s.scope_snapshot) scope
  where s.source_id<>target_source and (scope->>'dojo_id')::uuid=any(target_dojos)) then
  raise exception using errcode='23505',message='Dojo already belongs to a reviewed establishment source';end if;
 if previous.established_date=original_date and previous.evidence_reference=clean_reference and previous.scope_snapshot=snapshot then
  return previous.version;end if;
 insert into community_private.dojo_establishment_sources(source_id,established_date,evidence_reference,scope_snapshot,version)
 values(target_source,original_date,clean_reference,snapshot,expected_version+1)
 on conflict(source_id) do update set established_date=excluded.established_date,evidence_reference=excluded.evidence_reference,
  scope_snapshot=excluded.scope_snapshot,version=excluded.version,verified_at=clock_timestamp();
 insert into community_private.dojo_establishment_source_audit(source_id,established_date,evidence_reference,scope_snapshot,version)
 values(target_source,original_date,clean_reference,snapshot,expected_version+1);
 return expected_version+1;
end$function$
;
CREATE OR REPLACE FUNCTION community_private.publish_due_member_celebration(target_member uuid, celebration_kind text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog'
AS $function$
declare config community_private.celebration_settings%rowtype;person public.profiles%rowtype;
 prior community_private.celebration_occurrences%rowtype;today date;source_date date;source_version integer;
 occurrence_year integer;event_key text;post uuid;scopes jsonb;scope jsonb;title text;message text;years integer;suffix text;
begin
 if target_member is null or celebration_kind is null or celebration_kind not in('birthday','membership_anniversary') then
  raise exception using errcode='22023',message='Valid member and celebration kind required';end if;
 select * into config from community_private.celebration_settings where singleton for share;
 if not found or not config.enabled or config.system_author is null then
  raise exception using errcode='55000',message='Automatic celebrations are disabled';end if;
 -- The immutable evidence set can still grow. Freeze inserts before acquiring
 -- profile locks, matching verify_original_join_source's lock order. Otherwise a
 -- correction could invalidate the snapshot after validation but before commit.
 if celebration_kind='membership_anniversary' then
  lock table member_import_private.membership_joined_date_updates in share mode;
 end if;
 -- Deterministic locks serialize same-member/year retries and stabilize identity,
 -- current consent, active scopes and source evidence during one publication.
 perform p.id from public.profiles p where p.id in(target_member,config.system_author) order by p.id for update;
 select * into person from public.profiles where id=target_member;
 if not found or person.account_status<>'active' or person.date_of_passing is not null
  or nullif(btrim(person.full_name),'') is null then raise exception using errcode='42501',message='Member not eligible';end if;
 if not exists(select from public.profiles p where p.id=config.system_author and p.account_status='active' and p.date_of_passing is null) then
  raise exception using errcode='42501',message='Configured system author unavailable';end if;
 perform m.id from public.class_memberships m join public.classes c on c.id=m.class_id
  join public.dojos d on d.id=m.dojo_id and d.class_id=m.class_id
  where m.user_id=target_member order by m.id for share of m,c,d;
 perform 1 from community_private.celebration_preferences where member_id=target_member for share;
 perform 1 from community_private.original_join_sources where member_id=target_member for share;
 today:=(clock_timestamp() at time zone 'Asia/Jakarta')::date;occurrence_year:=extract(year from today)::integer;
 event_key:=celebration_kind||':'||target_member::text||':'||occurrence_year::text;
 select * into prior from community_private.celebration_occurrences where member_id=target_member and kind=celebration_kind and celebration_occurrences.event_year=occurrence_year;
 if prior.post_id is not null then
  return jsonb_build_object('post_id',prior.post_id,'event_key',event_key,'created',false);end if;
 select jsonb_agg(jsonb_build_object('class_id',s.class_id,'dojo_id',s.dojo_id) order by s.class_id,s.dojo_id) into scopes
 from (select distinct m.class_id,m.dojo_id from public.class_memberships m join public.classes c on c.id=m.class_id
  join public.dojos d on d.id=m.dojo_id and d.class_id=m.class_id
  where m.user_id=target_member and m.status='active' and c.is_active and d.active)s;
 if scopes is null or jsonb_array_length(scopes)>100 then raise exception using errcode='42501',message='Active celebration scopes unavailable';end if;
 if celebration_kind='birthday' then
  if not community_private.birthday_consented(target_member) then raise exception using errcode='42501',message='Current birthday consent required';end if;
  source_date:=person.date_of_birth;
  select version into source_version from community_private.celebration_preferences where member_id=target_member;
  title:='Happy Birthday, '||person.full_name||'!';
  message:=to_char(today,'FMDD FMMonth')||E'\n\nWishing you a wonderful birthday and another year of happiness, growth and martial arts training! From everyone at Jingwuguan Seibukan.';
 else
  source_date:=community_private.verified_original_join_date(target_member);
  if source_date is null or extract(year from source_date)>=occurrence_year then
   raise exception using errcode='22023',message='Verified completed JS anniversary required';end if;
  select version into source_version from community_private.original_join_sources where member_id=target_member;
  years:=occurrence_year-extract(year from source_date)::integer;
  suffix:=case when years%100 between 11 and 13 then 'th' when years%10=1 then 'st' when years%10=2 then 'nd' when years%10=3 then 'rd' else 'th' end;
  title:='Happy '||years::text||suffix||' JS Anniversary, '||person.full_name||'!';
  message:='Congratulations on '||years::text||case when years=1 then ' year' else ' years' end||' with Jingwuguan Seibukan! Thank you for your dedication and contributions to our martial arts community.';
 end if;
 if not public.memorial_anniversary_matches(source_date,today) then
  raise exception using errcode='22023',message='Only celebrations due today may be published';end if;
 -- No past-date parameter. No content/scopes/member facts accepted from a caller.
 insert into public.announcements(title,message,class_id,created_by,published,announcement_type)
 values(title,message,null,config.system_author,false,'general') returning id into post;
 insert into community_private.posts(announcement_id,event_date,historical) values(post,today,false);
 insert into community_private.sources(source_key,post_id,revision) values(event_key,post,1);
 for scope in select value from jsonb_array_elements(scopes) loop
  insert into community_private.scopes(post_id,class_id,dojo_id) values(post,(scope->>'class_id')::uuid,(scope->>'dojo_id')::uuid);
  insert into public.announcement_recipient_classes(announcement_id,class_id) values(post,(scope->>'class_id')::uuid) on conflict do nothing;
 end loop;
 insert into community_private.tags(post_id,member_id) values(post,target_member);
 insert into community_private.celebration_occurrences(member_id,kind,event_year,event_date,post_id,source_date,source_version,name_snapshot)
 values(target_member,celebration_kind,occurrence_year,today,post,source_date,source_version,person.full_name);
 -- Prevent a long-running transaction crossing midnight from publishing yesterday.
 if (clock_timestamp() at time zone 'Asia/Jakarta')::date<>today then
  raise exception using errcode='PT409',message='School date changed; retry';end if;
 update public.announcements set published=true where id=post;
 return jsonb_build_object('post_id',post,'event_key',event_key,'created',true);
end$function$
;
CREATE OR REPLACE FUNCTION community_private.publish_due_dojo_celebration(target_source uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog'
AS $function$
declare config community_private.celebration_settings%rowtype;source community_private.dojo_establishment_sources%rowtype;
 prior community_private.dojo_celebration_occurrences%rowtype;today date;year integer;years integer;
 event_key text;post uuid;scope jsonb;dojo_name text;suffix text;
begin
 if target_source is null then raise exception using errcode='22023',message='Reviewed dojo source required';end if;
 select * into config from community_private.celebration_settings where singleton for share;
 if not found or not config.enabled or config.system_author is null then
  raise exception using errcode='55000',message='Automatic celebrations are disabled';end if;
 -- Match source review's catalog-before-source order. Freeze catalog edits and
 -- source corrections until publication commits; serialize retries on the source.
 lock table public.classes,public.dojos in share mode;
 lock table community_private.dojo_establishment_sources in share mode;
 select * into source from community_private.dojo_establishment_sources where source_id=target_source for update;
 if not found or community_private.verified_dojo_establishment_date(target_source) is null then
  raise exception using errcode='22023',message='Current reviewed dojo source required';end if;
 if exists(select from jsonb_array_elements(source.scope_snapshot)s
  where (s->>'dojo_active')::boolean is distinct from true or (s->>'class_active')::boolean is distinct from true) then
  raise exception using errcode='42501',message='All reviewed dojo scopes must be active';end if;
 perform 1 from public.profiles where id=config.system_author and account_status='active' and date_of_passing is null for update;
 if not found then raise exception using errcode='42501',message='Configured system author unavailable';end if;
 today:=(clock_timestamp() at time zone 'Asia/Jakarta')::date;year:=extract(year from today)::integer;
 event_key:='dojo_anniversary:'||target_source::text||':'||year::text;
 select * into prior from community_private.dojo_celebration_occurrences where source_id=target_source and event_year=year;
 if prior.post_id is not null then return jsonb_build_object('post_id',prior.post_id,'event_key',event_key,'created',false);end if;
 years:=year-extract(year from source.established_date)::integer;
 if years<1 or not public.memorial_anniversary_matches(source.established_date,today) then
  raise exception using errcode='22023',message='Only completed dojo anniversaries due today may be published';end if;
 select string_agg(name,' / ' order by name) into dojo_name
 from (select distinct s->>'dojo_name' name from jsonb_array_elements(source.scope_snapshot)s)names;
 suffix:=case when years%100 between 11 and 13 then 'th' when years%10=1 then 'st' when years%10=2 then 'nd' when years%10=3 then 'rd' else 'th' end;
 insert into public.announcements(title,message,class_id,created_by,published,announcement_type)
 values('Happy '||years::text||suffix||' Anniversary, '||dojo_name||'!',
  'Celebrating '||years::text||case when years=1 then ' year' else ' years' end||' of martial arts training and community. From everyone at Jingwuguan Seibukan.',
  null,config.system_author,false,'general') returning id into post;
 insert into community_private.posts(announcement_id,event_date,historical) values(post,today,false);
 insert into community_private.sources(source_key,post_id,revision) values(event_key,post,1);
 for scope in select value from jsonb_array_elements(source.scope_snapshot) loop
  insert into community_private.scopes(post_id,class_id,dojo_id) values(post,(scope->>'class_id')::uuid,(scope->>'dojo_id')::uuid);
  insert into public.announcement_recipient_classes(announcement_id,class_id) values(post,(scope->>'class_id')::uuid) on conflict do nothing;
 end loop;
 insert into community_private.dojo_celebration_occurrences(source_id,event_year,event_date,post_id,source_date,source_version,scope_snapshot)
 values(target_source,year,today,post,source.established_date,source.version,source.scope_snapshot);
 if (clock_timestamp() at time zone 'Asia/Jakarta')::date<>today then
  raise exception using errcode='PT409',message='School date changed; retry';end if;
 update public.announcements set published=true where id=post;
 return jsonb_build_object('post_id',post,'event_key',event_key,'created',true);
end$function$
;
CREATE OR REPLACE FUNCTION community_private.bind_wall_email_review(target_email uuid, target_post uuid, recipient uuid, expected_revision integer)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog'
AS $function$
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
   raise exception using errcode='PT409',message='Wall review changed; retain original evidence';end if;
  return prior.outbox_id;
 end if;
 insert into community_private.wall_email_links(outbox_id,post_id,recipient_id,kind,source_revision,source_snapshot,outbox_snapshot)
 values(target_email,target_post,recipient,'wall_notice_v1',expected_revision,snapshot,to_jsonb(item)-'updated_at');
 return target_email;
end$function$
;
CREATE OR REPLACE FUNCTION public.save_my_wall_email_preference(enable_email boolean, expected_version integer)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog'
AS $function$
declare actor uuid:=auth.uid();address text;previous community_private.wall_email_preferences%rowtype;begin
 if not coalesce(public.is_active_app_user(actor),false) then raise exception using errcode='42501',message='Account unavailable';end if;
 if enable_email is null or expected_version is null or expected_version<0 or expected_version>=2147483647 then
  raise exception using errcode='22023',message='Invalid email preference';end if;
 -- Auth updates can synchronize the profile. Use Auth-before-profile order to
 -- avoid reversing that order, and recheck all eligibility after waiting.
 perform 1 from auth.users where id=actor for share;
 perform 1 from public.profiles where id=actor for update;
 if not coalesce(public.is_active_app_user(actor),false) then raise exception using errcode='42501',message='Account unavailable';end if;
 select * into previous from community_private.wall_email_preferences where member_id=actor for update;
 if coalesce(previous.version,0)<>expected_version then raise exception using errcode='PT409',message='Preferences changed; reload first';end if;
 address:=community_private.wall_verified_email(actor);
 if enable_email and address is null then raise exception using errcode='42501',message='Verify your current email before enabling wall emails';end if;
 if coalesce(previous.enabled,false)=enable_email and (not enable_email or previous.consent_address=address) then
  return public.get_my_wall_email_preference();end if;
 insert into community_private.wall_email_preferences(member_id,enabled,consent_address,version)
 values(actor,enable_email,case when enable_email then address end,expected_version+1)
 on conflict(member_id) do update set enabled=excluded.enabled,consent_address=excluded.consent_address,
  version=excluded.version,updated_at=clock_timestamp();
 insert into community_private.wall_email_preference_audit(member_id,actor_id,enabled,consent_address,version)
 values(actor,actor,enable_email,case when enable_email then address end,expected_version+1);
 return public.get_my_wall_email_preference();
end$function$
;
CREATE OR REPLACE FUNCTION community_private.bind_consented_wall_email_review(target_email uuid, target_post uuid, recipient uuid, expected_revision integer, expected_preference_version integer)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog'
AS $function$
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
   raise exception using errcode='PT409',message='Original consent cannot be replaced';end if;
 elsif exists(select from community_private.wall_email_links where outbox_id=target_email) then
  raise exception using errcode='PT409',message='Existing unpinned work cannot acquire later consent';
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
end$function$
;
CREATE OR REPLACE FUNCTION community_private.quarantine_wall_photo(target_path text, created_before timestamp with time zone, expected_storage_id uuid, expected_metadata jsonb, review_reference text)
 RETURNS boolean
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog'
AS $function$
declare r community_private.photo_upload_reservations%rowtype;o storage.objects%rowtype;object_count integer;
begin
 if target_path is null or length(target_path)>160 or created_before is null or not isfinite(created_before) or created_before>statement_timestamp()
  or review_reference is null or length(btrim(review_reference)) not between 1 and 2048 or review_reference~'[[:cntrl:]]'
  or (expected_storage_id is null)<>(expected_metadata is null) then raise exception using errcode='22023',message='Exact photo review required';end if;
 select * into r from community_private.photo_upload_reservations where object_path=target_path;
 if not found or r.created_at>=created_before then raise exception using errcode='22023',message='Reviewed reservation unavailable';end if;
 -- Same lock as reservation and publication. A publisher that has already won
 -- must finish before the attachment test; a later publisher sees the marker.
 perform id from public.profiles where id=r.actor_id for update;
 if exists(select from community_private.post_images where object_path=target_path)
  or exists(select from community_private.publication_requests p where p.payload->'photos' ? target_path) then
  raise exception using errcode='55000',message='Published photo must be retained';end if;
 if exists(select from community_private.photo_upload_quarantines where object_path=target_path) then return false;end if;
 select count(*) into object_count from storage.objects where bucket_id='wall-post-photos' and name=target_path;
 if object_count>1 then raise exception using errcode='PT409',message='Storage identity changed';end if;
 select * into o from storage.objects where bucket_id='wall-post-photos' and name=target_path for share;
 if o.id is distinct from expected_storage_id or o.metadata is distinct from expected_metadata
  or (o.id is not null and (o.metadata->>'mimetype' is distinct from 'image/jpeg' or o.metadata->>'size' is distinct from r.byte_size::text)) then
  raise exception using errcode='PT409',message='Storage evidence changed';end if;
 insert into community_private.photo_upload_quarantines(object_path,review_reference,observed_storage_id,observed_metadata)
 values(target_path,btrim(review_reference),o.id,o.metadata);
 return true;
end$function$
;
CREATE OR REPLACE FUNCTION public.publish_wall_instructor_appointment(request_id uuid, source_occurrence uuid, original_date date, source_note text, selected_scopes jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog'
AS $function$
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
  if not found then raise exception using errcode='PT409',message='Posting scope changed';end if;
 end loop;
 select p.full_name,c.name into member_name,class_name from public.profiles p cross join public.classes c where p.id=h.member_id and c.id=h.class_id;
 payload:=jsonb_build_object('occurrence',source_occurrence,'date',original_date,'sourceNote',btrim(source_note),'scopes',normalized);
 select * into prior from community_private.instructor_publications l where l.actor_id=actor and l.request_id=publish_wall_instructor_appointment.request_id;
 if found then
  if prior.payload is distinct from payload or exists(select from community_private.posts where announcement_id=prior.post_id and source_revision<>1) or public.get_wall_post(prior.post_id) is null then
   raise exception using errcode='PT409',message='Saved appointment differs; review the wall';end if;
  return public.get_wall_post(prior.post_id);
 end if;
 if exists(select from community_private.instructor_publications where occurrence_id=source_occurrence) then
  raise exception using errcode='PT409',message='This appointment already has a wall post';end if;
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
end$function$
;
CREATE OR REPLACE FUNCTION public.revise_wall_instructor_appointment(target_post uuid, expected_revision integer, request_id uuid, original_date date, source_note text, selected_scopes jsonb, retract boolean DEFAULT false)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog'
AS $function$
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
  if not found then raise exception using errcode='PT409',message='Posting scope changed';end if;
 end loop;
 select * into strict p from community_private.posts where announcement_id=target_post for update;
 -- Recheck old scope after locking the post: another correction may have moved it.
 if not community_private.can_moderate(target_post) then raise exception using errcode='42501',message='Appointment scope changed';end if;
 select pr.full_name,c.name into member_name,class_name from public.profiles pr cross join public.classes c where pr.id=link.member_id and c.id=link.class_id;
 payload:=jsonb_build_object('occurrence',link.occurrence_id,'date',original_date,'sourceNote',btrim(source_note),'scopes',normalized,'retracted',retract,'expectedRevision',expected_revision);
 select * into prior from community_private.instructor_publication_revisions r where r.actor_id=actor and r.request_id=revise_wall_instructor_appointment.request_id;
 if found then
  if prior.post_id<>target_post or prior.payload is distinct from payload or prior.revision<>p.source_revision then raise exception using errcode='PT409',message='Saved correction differs; refresh the wall';end if;
  return jsonb_build_object('postId',target_post,'revision',p.source_revision,'retracted',p.retracted,'post',public.get_wall_post(target_post));
 end if;
 if p.source_revision<>expected_revision then raise exception using errcode='PT409',message='Appointment changed; refresh the wall';end if;
 insert into community_private.instructor_publication_revisions values(target_post,p.source_revision+1,actor,request_id,payload,member_name,class_name,retract,clock_timestamp());
 delete from community_private.scopes where post_id=target_post;
 insert into community_private.scopes select target_post,(s->>'classId')::uuid,(s->>'dojoId')::uuid from jsonb_array_elements(normalized)s;
 update community_private.posts set event_date=original_date,historical=historical or original_date<today,
  retracted=retract,source_revision=p.source_revision+1 where announcement_id=target_post;
 update community_private.sources set revision=p.source_revision+1,revoked=retract where source_key='instructor-appointment:'||link.occurrence_id::text;
 update public.announcements set title='Instructor Appointment',message=member_name||' was appointed as an instructor for '||class_name||'.' where id=target_post;
 return jsonb_build_object('postId',target_post,'revision',p.source_revision+1,'retracted',retract,'post',public.get_wall_post(target_post));
end$function$
;
CREATE OR REPLACE FUNCTION community_private.quarantine_wallpaper(target_path text, created_before timestamp with time zone, expected_storage_id uuid, expected_metadata jsonb, review_reference text)
 RETURNS boolean
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog'
AS $function$
declare r community_private.wallpaper_upload_reservations%rowtype;o storage.objects%rowtype;object_count integer;
begin
 if target_path is null or length(target_path)>160 or created_before is null or not isfinite(created_before) or created_before>statement_timestamp()
  or review_reference is null or length(btrim(review_reference)) not between 1 and 2048 or review_reference~'[[:cntrl:]]'
  or (expected_storage_id is null)<>(expected_metadata is null) then raise exception using errcode='22023',message='Exact wallpaper review required';end if;
 select * into r from community_private.wallpaper_upload_reservations where object_path=target_path;
 if not found or r.created_at>=created_before then raise exception using errcode='22023',message='Reviewed reservation unavailable';end if;
 -- Same lock as reservation and publication. A publisher that has already won
 -- must finish before the attachment test; a later publisher sees the marker.
 perform id from public.profiles where id=r.actor_id for update;
 if exists(select from community_private.wallpaper_attachment_history where object_path=target_path)
  or exists(select from community_private.wallpapers p where p.object_path=target_path) then
  raise exception using errcode='55000',message='Previously attached wallpaper must be retained';end if;
 if exists(select from community_private.wallpaper_upload_quarantines where object_path=target_path) then return false;end if;
 select count(*) into object_count from storage.objects where bucket_id='member-wallpapers' and name=target_path;
 if object_count>1 then raise exception using errcode='PT409',message='Storage identity changed';end if;
 select * into o from storage.objects where bucket_id='member-wallpapers' and name=target_path for share;
 if o.id is distinct from expected_storage_id or o.metadata is distinct from expected_metadata
  or (o.id is not null and (o.metadata->>'mimetype' is distinct from 'image/jpeg' or o.metadata->>'size' is distinct from r.byte_size::text)) then
  raise exception using errcode='PT409',message='Storage evidence changed';end if;
 insert into community_private.wallpaper_upload_quarantines(object_path,review_reference,observed_storage_id,observed_metadata)
 values(target_path,btrim(review_reference),o.id,o.metadata);
 return true;
end$function$
;
CREATE OR REPLACE FUNCTION public.get_dojo_anniversary_details(target_dojos uuid[])
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog'
AS $function$
declare snapshot jsonb; source community_private.dojo_establishment_sources%rowtype; matches integer;
begin
 if not coalesce(public.is_active_super_admin(auth.uid()),false) then raise exception using errcode='42501',message='Super Admin access required';end if;
 snapshot:=community_private.dojo_establishment_scope_snapshot(target_dojos);
 if snapshot is null then raise exception using errcode='22023',message='Dojo scope unavailable';end if;
 select count(*) into matches from community_private.dojo_establishment_sources s where exists(
  select from jsonb_array_elements(s.scope_snapshot) scope where (scope->>'dojo_id')::uuid=any(target_dojos));
 if matches>1 then raise exception using errcode='PT409',message='These dojos have separate establishment records';end if;
 select * into source from community_private.dojo_establishment_sources s where exists(
  select from jsonb_array_elements(s.scope_snapshot) scope where (scope->>'dojo_id')::uuid=any(target_dojos));
 if source.source_id is not null and
  (select array_agg((scope->>'dojo_id')::uuid order by (scope->>'dojo_id')::uuid) from jsonb_array_elements(source.scope_snapshot) scope)
  is distinct from (select array_agg(id order by id) from unnest(target_dojos) id) then
  raise exception using errcode='PT409',message='Review the complete establishment scope before editing';end if;
 return jsonb_build_object('source_id',source.source_id,'established_date',source.established_date,
  'evidence_reference',source.evidence_reference,'version',coalesce(source.version,0),'scopes',snapshot);
end$function$
;
CREATE OR REPLACE FUNCTION public.save_dojo_anniversary_details(target_dojos uuid[], expected_source_id uuid, expected_version integer, reviewed_scopes jsonb, original_date date, evidence_reference text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog'
AS $function$
declare actor uuid:=auth.uid(); current_source jsonb; source_id uuid; next_version integer;
begin
 if not coalesce(public.is_active_super_admin(actor),false) then raise exception using errcode='42501',message='Super Admin access required';end if;
 perform 1 from public.profiles where id=actor for share;
 if not coalesce(public.is_active_super_admin(actor),false) then raise exception using errcode='42501',message='Super Admin access required';end if;
 lock table public.classes,public.dojos in share mode;
 lock table community_private.dojo_establishment_sources in share row exclusive mode;
 current_source:=public.get_dojo_anniversary_details(target_dojos);
 if expected_version is null or (current_source->>'version')::integer<>expected_version
  or (current_source->>'source_id')::uuid is distinct from expected_source_id then
  raise exception using errcode='PT409',message='The establishment record changed; reload before saving';end if;
 source_id:=coalesce(expected_source_id,gen_random_uuid());
 next_version:=community_private.verify_dojo_establishment_source(source_id,target_dojos,original_date,evidence_reference,expected_version,reviewed_scopes);
 if next_version<>expected_version then
  insert into community_private.dojo_establishment_actor_audit(source_id,version,actor_id) values(source_id,next_version,actor);
 end if;
 return public.get_dojo_anniversary_details(target_dojos);
end$function$
;
commit;
