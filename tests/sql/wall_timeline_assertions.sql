-- Local only. Runs after the existing class timeline fixtures, within their rollback.
update public.class_memberships set joined_date=date '2020-01-10' where id in(public.myclass_test_id(301),public.myclass_test_id(302));
update public.class_memberships set joined_date=null where id=public.myclass_test_id(303);
update public.class_memberships set joined_date=current_date+10 where id=public.myclass_test_id(305);
insert into public.events(id,title,starts_at,class_id,created_by,location) values
(public.myclass_test_id(499),'Later',now()+interval '1 year',public.myclass_test_id(101),current_setting('myclass.admin')::uuid,'Dojo A');
set local session_replication_role=origin;
set local role authenticated;
select set_config('request.jwt.claim.sub',current_setting('myclass.reader'),true);
do $$declare a uuid:=public.myclass_test_id(101);d uuid:=public.myclass_test_id(201);r jsonb;cur jsonb;items jsonb:='[]';begin
 r:=public.get_wall_timeline(target_class=>a,filter_kind=>'enrollment');
 if jsonb_array_length(r->'items')<>1 or r#>>'{items,0,event_date}'<>'2020-01-10' or r::text ~ 'email|phone|date_of_birth' then raise exception 'Enrollment source or privacy %',r; end if;
 if r->'items'<>public.get_wall_timeline(target_dojo=>d,filter_kind=>'enrollment')->'items' then raise exception 'Dojo join'; end if;
 if jsonb_array_length(public.get_wall_timeline(target_dojo=>public.myclass_test_id(202))->'items')<>1 then raise exception 'Other dojo boundary'; end if;
 foreach r in array array[public.get_wall_timeline(target_class=>a,filter_kind=>'past'),public.get_wall_timeline(target_dojo=>d,filter_kind=>'past')] loop
 if jsonb_array_length(r->'items')<>1 or r#>>'{items,0,title}'<>'Class A event' or r#>>'{items,0,event_time}'<>'17:00:00' then raise exception 'Past event filter';end if;
 end loop;
 loop
 r:=public.get_wall_timeline(a,null,(cur->>'sort_key')::timestamp,cur->>'kind',(cur->>'id')::uuid,1);
 items:=items||(r->'items');cur:=r->'next_cursor';
 exit when cur='null'::jsonb;
 if jsonb_array_length(items)>12 then raise exception 'Stalled';end if;
 end loop;
 if jsonb_array_length(items)<>8 or items<>public.get_wall_timeline(target_class=>a)->'items' then raise exception 'Cursor or duplicate';end if;
 begin perform public.get_wall_timeline(target_class=>public.myclass_test_id(104));raise exception 'Scope';exception when insufficient_privilege then null;end;
 begin perform public.get_wall_timeline(a,d);raise exception 'Mixed scope';exception when invalid_parameter_value then null;end;
end$$;
select set_config('request.jwt.claim.sub',current_setting('myclass.admin'),true);
do $$begin
 if jsonb_array_length(public.get_wall_timeline(target_dojo=>public.myclass_test_id(202),filter_kind=>'enrollment')->'items')<>1 then raise exception 'Admin';end if;
 if public.get_wall_timeline(target_dojo=>'849e3573-dc96-4a9a-9ea2-5d5051aef7e1')->>'wall_name' is null then raise exception 'Shared name';end if;
end$$;
rollback;
select 'timeline passed';
