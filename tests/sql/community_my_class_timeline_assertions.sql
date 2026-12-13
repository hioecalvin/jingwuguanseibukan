-- Runs only inside the runner's disposable local database clone; always rolls back.
begin;
set local timezone='UTC';
create function public.myclass_test_id(n integer) returns uuid language sql immutable as $$
 select ('fe010000-0000-4000-8000-'||lpad(n::text,12,'0'))::uuid
$$;
create temporary table myclass_people as
 select id,row_number() over(order by id) n from public.profiles
 where not is_super_admin and account_status='active' and date_of_passing is null and auth_user_id=id limit 5;
do $$begin if (select count(*) from myclass_people)<>5 then raise exception 'Need five local rehearsal identities';end if;end$$;
select set_config('myclass.reader',(select id::text from myclass_people where n=1),true);
select set_config('myclass.other_dojo',(select id::text from myclass_people where n=2),true);
select set_config('myclass.inactive',(select id::text from myclass_people where n=3),true);
select set_config('myclass.rejected',(select id::text from myclass_people where n=4),true);
select set_config('myclass.admin',(select id::text from public.profiles where is_super_admin and account_status='active' and date_of_passing is null limit 1),true);
-- The clone contains real catalog objects and synthetic recovery identities.
-- Fixtures bypass write-side fanout only; all production reader helpers stay intact.
set local session_replication_role=replica;
insert into public.classes(id,name) values
 (public.myclass_test_id(101),'MyClass A'),(public.myclass_test_id(102),'MyClass B'),
 (public.myclass_test_id(103),'MyClass rejected'),(public.myclass_test_id(104),'MyClass other');
insert into public.dojos(id,class_id,name) values
 (public.myclass_test_id(201),public.myclass_test_id(101),'Dojo A'),
 (public.myclass_test_id(202),public.myclass_test_id(101),'Dojo B'),
 (public.myclass_test_id(203),public.myclass_test_id(102),'Dojo C'),
 (public.myclass_test_id(204),public.myclass_test_id(103),'Dojo D'),
 (public.myclass_test_id(205),public.myclass_test_id(104),'Dojo E');
insert into public.class_memberships(id,user_id,class_id,dojo_id,status)
select public.myclass_test_id(300+n::int),id,public.myclass_test_id(101),
 public.myclass_test_id(case n when 2 then 202 else 201 end),
 (case n when 3 then 'inactive' else 'active' end)::public.membership_status
from myclass_people where n<>4;
insert into public.class_memberships(id,user_id,class_id,dojo_id,status) values
 (public.myclass_test_id(310),current_setting('myclass.reader')::uuid,public.myclass_test_id(102),public.myclass_test_id(203),'inactive');
insert into public.announcements(id,title,message,class_id,published,created_at,created_by)
select public.myclass_test_id(n),'Timeline fixture '||n,'Body '||n,
 case when n=411 then public.myclass_test_id(102) when n=412 then null else public.myclass_test_id(101) end,
 n<>406,timestamptz '2024-06-07 10:00:00+00',current_setting('myclass.admin')::uuid
from unnest(array[401,402,403,404,405,406,410,411,412,413])n;
insert into community_private.posts(announcement_id,event_date,event_time,historical,retracted)
select public.myclass_test_id(n),date '2024-06-07',time '17:00',n=402,n=405
from unnest(array[401,402,403,404,405,406])n;
insert into community_private.scopes(post_id,class_id,dojo_id)
select public.myclass_test_id(n),public.myclass_test_id(101),public.myclass_test_id(case when n=404 then 202 else 201 end)
from unnest(array[401,402,403,404,405,406])n;
insert into community_private.scopes values(public.myclass_test_id(403),public.myclass_test_id(101),public.myclass_test_id(202));
insert into public.announcement_recipient_classes values
 (public.myclass_test_id(411),public.myclass_test_id(101)),
 (public.myclass_test_id(413),public.myclass_test_id(102));
-- Deliberate cross-source ID/timestamp collision verifies the kind cursor.
insert into public.events(id,title,description,starts_at,end_at,class_id,created_by,location) values
 (public.myclass_test_id(410),'Class A event','Event body',timestamptz '2024-06-07 10:00+00',timestamptz '2024-06-07 11:00+00',public.myclass_test_id(101),current_setting('myclass.admin')::uuid,'Dojo A'),
 (public.myclass_test_id(420),'Class B event','Hidden event',timestamptz '2024-06-08 10:00+00',null,public.myclass_test_id(102),current_setting('myclass.admin')::uuid,null);
set local session_replication_role=origin;
create temporary table myclass_read_snapshot as select
 (select jsonb_agg(to_jsonb(a) order by id) from public.announcements a) announcements,
 (select jsonb_agg(to_jsonb(n) order by id) from public.notifications n) notifications,
 (select jsonb_agg(to_jsonb(e) order by id) from public.email_outbox e) emails;
set local role authenticated;
select set_config('request.jwt.claim.sub',current_setting('myclass.reader'),true);
set local timezone='Pacific/Honolulu';
do $$declare result jsonb;classes jsonb;page jsonb;cursor jsonb;item jsonb;seen text[]:='{}';expected text[];steps integer:=0;
begin
 classes:=public.get_my_enrolled_classes()->'classes';
 if (select count(*) from jsonb_array_elements(classes)x where x->>'name' like 'MyClass%')<>2
  or not exists(select from jsonb_array_elements(classes)x where x->>'name'='MyClass B' and x->'dojos'->0->>'status'='inactive')
  or exists(select from jsonb_array_elements(classes)x where x->>'name' in('MyClass rejected','MyClass other')) then
  raise exception 'Enrollment identity/status boundary changed';end if;
 result:=public.get_my_class_timeline(public.myclass_test_id(101));
 expected:=array['wall:'||public.myclass_test_id(403),'wall:'||public.myclass_test_id(402),'wall:'||public.myclass_test_id(401),
  'event:'||public.myclass_test_id(410),'announcement:'||public.myclass_test_id(411),'announcement:'||public.myclass_test_id(410)];
 if (select array_agg((x->>'kind')||':'||(x->>'id') order by ord) from jsonb_array_elements(result->'items') with ordinality e(x,ord)) is distinct from expected then
  raise exception 'Timeline audience/order/dedup mismatch';end if;
 for item in select value from jsonb_array_elements(result->'items') loop
  if item->>'sort_key'<>'2024-06-07T17:00:00' then raise exception 'Sort is not Jakarta-normalized';end if;
  if item->>'kind'='wall' and item->'post' is distinct from public.get_wall_post((item->>'id')::uuid) then raise exception 'Wall canonical projection changed';end if;
  if item->>'kind'='event' and (item->>'event_date'<>'2024-06-07' or item->>'event_time'<>'17:00:00' or item->>'location'<>'Dojo A') then raise exception 'Event details changed';end if;
 end loop;
 loop
  page:=public.get_my_class_timeline(public.myclass_test_id(101),(cursor->>'sort_key')::timestamp,cursor->>'kind',(cursor->>'id')::uuid,1);
  if jsonb_array_length(page->'items')<>1 then raise exception 'Pagination skipped item';end if;
  seen:=array_append(seen,(page->'items'->0->>'kind')||':'||(page->'items'->0->>'id'));
  cursor:=page->'next_cursor';steps:=steps+1;
  exit when cursor='null'::jsonb;
  if steps>6 then raise exception 'Pagination does not terminate';end if;
 end loop;
 if seen is distinct from expected then raise exception 'Tie pagination duplicated/skipped item';end if;
 if public.get_my_class_timeline(public.myclass_test_id(102))->'items'<>'[]'::jsonb then raise exception 'Inactive enrollment expanded audience';end if;
 begin perform public.get_my_class_timeline(public.myclass_test_id(103));raise exception 'Rejected access allowed';exception when insufficient_privilege then null;end;
 begin perform public.get_my_class_timeline(public.myclass_test_id(104));raise exception 'Foreign class access allowed';exception when insufficient_privilege then null;end;
 begin perform public.get_my_class_timeline(null);raise exception 'Null class allowed';exception when invalid_parameter_value then null;end;
 begin perform public.get_my_class_timeline(public.myclass_test_id(101),null,null,null,51);raise exception 'Oversized page allowed';exception when invalid_parameter_value then null;end;
 begin perform public.get_my_class_timeline(public.myclass_test_id(101),null,null,null,0);raise exception 'Zero page allowed';exception when invalid_parameter_value then null;end;
 begin perform public.get_my_class_timeline(public.myclass_test_id(101),null,null,null,null);raise exception 'Null page allowed';exception when invalid_parameter_value then null;end;
 begin perform public.get_my_class_timeline(public.myclass_test_id(101),timestamp '2024-01-01',null,null,1);raise exception 'Partial cursor allowed';exception when invalid_parameter_value then null;end;
 begin perform public.get_my_class_timeline(public.myclass_test_id(101),timestamp 'infinity','wall',public.myclass_test_id(401),1);raise exception 'Infinite cursor allowed';exception when invalid_parameter_value then null;end;
 begin perform public.get_my_class_timeline(public.myclass_test_id(101),timestamp '2024-01-01','unknown',public.myclass_test_id(401),1);raise exception 'Invalid kind allowed';exception when invalid_parameter_value then null;end;
end$$;
select set_config('request.jwt.claim.sub',current_setting('myclass.other_dojo'),true);
do $$declare result jsonb;begin
 result:=public.get_my_class_timeline(public.myclass_test_id(101));
 if (select count(*) from jsonb_array_elements(result->'items')x where x->>'kind'='wall')<>2
  or exists(select from jsonb_array_elements(result->'items')x where x->>'kind'='wall' and (x->>'id')::uuid not in(public.myclass_test_id(403),public.myclass_test_id(404))) then
  raise exception 'Other dojo wall audience leaked';end if;
end$$;
select set_config('request.jwt.claim.sub',current_setting('myclass.inactive'),true);
do $$begin if public.get_my_class_timeline(public.myclass_test_id(101))->'items'<>'[]'::jsonb then raise exception 'Inactive member timeline leaked';end if;end$$;
select set_config('request.jwt.claim.sub',current_setting('myclass.admin'),true);
do $$begin
 begin perform public.get_my_class_timeline(public.myclass_test_id(101));raise exception 'Admin personal enrollment bypass';exception when insufficient_privilege then null;end;
end$$;
select set_config('request.jwt.claim.sub','',true);
do $$begin
 begin perform public.get_my_enrolled_classes();raise exception 'Missing caller allowed';exception when insufficient_privilege then null;end;
 begin perform public.get_my_class_timeline(public.myclass_test_id(101));raise exception 'Missing caller timeline allowed';exception when insufficient_privilege then null;end;
end$$;
reset role;
update public.profiles set account_status='disabled' where id=current_setting('myclass.reader')::uuid;
set local role authenticated;
select set_config('request.jwt.claim.sub',current_setting('myclass.reader'),true);
do $$begin
 begin perform public.get_my_enrolled_classes();raise exception 'Disabled caller allowed';exception when insufficient_privilege then null;end;
 begin perform public.get_my_class_timeline(public.myclass_test_id(101));raise exception 'Disabled timeline allowed';exception when insufficient_privilege then null;end;
end$$;
reset role;
set local timezone='UTC';
do $$declare snapshot record;sig text;begin
 foreach sig in array array['public.get_my_enrolled_classes()','public.get_my_class_timeline(uuid,timestamp without time zone,text,uuid,integer)'] loop
  if not has_function_privilege('authenticated',sig,'execute') or has_function_privilege('anon',sig,'execute') or has_function_privilege('service_role',sig,'execute') then raise exception 'Reader grants mismatch';end if;
  if not exists(select from pg_proc where oid=to_regprocedure(sig) and prosecdef and provolatile='s' and proconfig=array['search_path=pg_catalog']) then raise exception 'Reader hardening mismatch';end if;
 end loop;
 select * into snapshot from myclass_read_snapshot;
 if snapshot.announcements is distinct from (select jsonb_agg(to_jsonb(a) order by id) from public.announcements a)
  or snapshot.notifications is distinct from (select jsonb_agg(to_jsonb(n) order by id) from public.notifications n)
  or snapshot.emails is distinct from (select jsonb_agg(to_jsonb(e) order by id) from public.email_outbox e) then raise exception 'Reader content or delivery side effects';end if;
end$$;
rollback;
select 'MYCLASS_TIMELINE_ACCEPTANCE_PASSED';
