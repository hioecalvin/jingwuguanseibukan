-- Existing-schema local clone only. Synthetic classes/assignments; all transactional data rolled back.
begin;
create function public.learning_test_id(n integer) returns uuid language sql immutable as $$select ('fe020000-0000-4000-8000-'||lpad(n::text,12,'0'))::uuid$$;
create temporary table learning_people as select id,row_number() over(order by id)n from public.profiles
 where not is_super_admin and account_status='active' and date_of_passing is null and auth_user_id=id limit 4;
do $$begin if (select count(*) from learning_people)<>4 then raise exception 'Four local fixture accounts required';end if;end$$;
select set_config('learning.admin',(select id::text from learning_people where n=1),true);
select set_config('learning.member',(select id::text from learning_people where n=2),true);
select set_config('learning.outsider',(select id::text from learning_people where n=3),true);
select set_config('learning.super',(select id::text from profiles where is_super_admin and account_status='active' and date_of_passing is null limit 1),true);
set local session_replication_role=replica;
insert into public.classes(id,name) values(public.learning_test_id(101),'Dictionary fixture A'),(public.learning_test_id(102),'Dictionary fixture B');
insert into public.dojos(id,class_id,name) values(public.learning_test_id(201),public.learning_test_id(101),'Dictionary dojo A'),(public.learning_test_id(202),public.learning_test_id(102),'Dictionary dojo B');
insert into public.dojo_admin_assignments(user_id,class_id,dojo_id,active,assigned_by) values(current_setting('learning.admin')::uuid,public.learning_test_id(101),public.learning_test_id(201),true,current_setting('learning.super')::uuid);
insert into public.class_memberships(id,user_id,class_id,dojo_id,status) values(public.learning_test_id(301),current_setting('learning.member')::uuid,public.learning_test_id(101),public.learning_test_id(201),'active'),(public.learning_test_id(302),current_setting('learning.admin')::uuid,public.learning_test_id(101),public.learning_test_id(201),'active');
set local session_replication_role=origin;
create temporary table learning_snapshot as select
 (select md5(string_agg(to_jsonb(r)::text,E'\n' order by id)) from auth.users r) auth,
 (select md5(string_agg(to_jsonb(r)::text,E'\n' order by id)) from public.profiles r) profiles,
 (select md5(string_agg(to_jsonb(r)::text,E'\n' order by id)) from public.class_memberships r) memberships,
 (select jsonb_agg(to_jsonb(r) order by id) from public.notifications r) notifications,
 (select jsonb_agg(to_jsonb(r) order by id) from public.email_outbox r) emails;
set local role authenticated;
select set_config('request.jwt.claim.sub',current_setting('learning.admin'),true);
do $$declare e jsonb;begin
 if not exists(select from jsonb_array_elements(public.get_dictionary_management_classes())x where x->>'id'=public.learning_test_id(101)::text) then raise exception 'Assigned admin class missing';end if;
 begin perform public.save_class_description(public.learning_test_id(102),0,'Wrong scope');raise exception 'Cross-class description write allowed';exception when insufficient_privilege then null;end;
 if public.save_class_description(public.learning_test_id(101),0,'Description fixture')->>'revision'<>'1' then raise exception 'Description creation failed';end if;
 begin perform public.save_class_description(public.learning_test_id(101),0,'Stale');raise exception 'Stale description write allowed';exception when sqlstate 'PT409' then null;end;
 e:=public.save_class_dictionary_entry(public.learning_test_id(101),null,null,'japanese','Script fixture','Pronunciation fixture','Bahasa fixture','draft');
 perform set_config('learning.entry',e->>'id',true);
 if jsonb_array_length(public.get_class_dictionary(public.learning_test_id(101),'',null,null,25,true)->'items')<>1 then raise exception 'Admin draft missing';end if;
end$$;
select set_config('request.jwt.claim.sub',current_setting('learning.member'),true);
do $$begin
 if jsonb_array_length(public.get_class_dictionary(public.learning_test_id(101))->'items')<>0 then raise exception 'Member sees draft';end if;
 begin perform public.get_class_dictionary(public.learning_test_id(101),'',null,null,25,true);raise exception 'Member draft request allowed';exception when insufficient_privilege then null;end;
 begin perform public.save_class_dictionary_entry(public.learning_test_id(101),null,null,'japanese','X','X','X','published');raise exception 'Member write allowed';exception when insufficient_privilege then null;end;
 begin perform 1 from class_learning_private.dictionary;raise exception 'Direct table access allowed';exception when insufficient_privilege then null;end;
end$$;
select set_config('request.jwt.claim.sub',current_setting('learning.admin'),true);
do $$declare e jsonb;begin
 e:=public.save_class_dictionary_entry(public.learning_test_id(101),current_setting('learning.entry')::uuid,1,'japanese','Script fixture','Pronunciation fixture','Bahasa fixture','published');
 if e->>'revision'<>'2' then raise exception 'Publish revision failed';end if;
 begin perform public.save_class_dictionary_entry(public.learning_test_id(101),current_setting('learning.entry')::uuid,1,'japanese','X','X','X','archived');raise exception 'Stale dictionary write allowed';exception when sqlstate 'PT409' then null;end;
 begin perform public.save_class_dictionary_entry(public.learning_test_id(102),current_setting('learning.entry')::uuid,2,'japanese','X','X','X','archived');raise exception 'Cross-class dictionary write allowed';exception when insufficient_privilege then null;end;
end$$;
select set_config('request.jwt.claim.sub',current_setting('learning.member'),true);
do $$declare result jsonb;begin
 result:=public.get_class_dictionary(public.learning_test_id(101),'Bahasa','japanese');
 if jsonb_array_length(result->'items')<>1 or result->'items'->0->'martial_arts'->0->>'id'<>public.learning_test_id(101)::text then raise exception 'Published dictionary class/search mismatch';end if;
 if jsonb_array_length(public.get_class_dictionary(public.learning_test_id(101),'Bahasa','chinese')->'items')<>0 then raise exception 'Language filter mismatch';end if;
end$$;
select set_config('request.jwt.claim.sub',current_setting('learning.outsider'),true);
do $$begin
 if public.get_class_learning_context(public.learning_test_id(101))->>'enrolled'<>'false' then raise exception 'About enrollment mismatch';end if;
 begin perform public.get_class_dictionary(public.learning_test_id(101));raise exception 'Unenrolled dictionary read allowed';exception when insufficient_privilege then null;end;
end$$;
reset role;
update public.dojo_admin_assignments set active=false where user_id=current_setting('learning.admin')::uuid and class_id=public.learning_test_id(101);
set local role authenticated;
select set_config('request.jwt.claim.sub',current_setting('learning.admin'),true);
do $$begin
 begin perform public.save_class_dictionary_entry(public.learning_test_id(101),current_setting('learning.entry')::uuid,2,'japanese','X','X','X','archived');raise exception 'Revoked admin write allowed';exception when insufficient_privilege then null;end;
end$$;
select set_config('request.jwt.claim.sub',current_setting('learning.super'),true);
select public.save_class_dictionary_entry(public.learning_test_id(101),current_setting('learning.entry')::uuid,2,'japanese','Script fixture','Pronunciation fixture','Bahasa fixture','archived');
select set_config('request.jwt.claim.sub',current_setting('learning.member'),true);
do $$begin if jsonb_array_length(public.get_class_dictionary(public.learning_test_id(101))->'items')<>0 then raise exception 'Archived entry shown to member';end if;end$$;
reset role;
do $$declare baseline record;begin
 if (select count(*) from class_learning_private.audit where class_id=public.learning_test_id(101))<>4 then raise exception 'Audit count mismatch';end if;
 select * into baseline from learning_snapshot;
 if baseline.auth is distinct from (select md5(string_agg(to_jsonb(r)::text,E'\n' order by id)) from auth.users r)
 or baseline.profiles is distinct from (select md5(string_agg(to_jsonb(r)::text,E'\n' order by id)) from public.profiles r)
 or baseline.memberships is distinct from (select md5(string_agg(to_jsonb(r)::text,E'\n' order by id)) from public.class_memberships r)
 or baseline.notifications is distinct from (select jsonb_agg(to_jsonb(r) order by id) from public.notifications r)
 or baseline.emails is distinct from (select jsonb_agg(to_jsonb(r) order by id) from public.email_outbox r) then raise exception 'Unexpected member/account/delivery mutation';end if;
end$$;
rollback;
select 'CLASS_LEARNING_EXISTING_SCHEMA_ASSERTIONS_PASSED';
