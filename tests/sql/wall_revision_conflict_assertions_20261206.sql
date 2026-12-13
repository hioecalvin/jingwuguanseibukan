begin;
select set_config('request.jwt.claim.role','service_role',true);
create temp table revision_context as select
 (select id from public.profiles where public.is_active_super_admin(id) order by id limit 1) administrator,
 m.user_id member,m.class_id,m.dojo_id from public.class_memberships m
 where public.is_active_app_user(m.user_id) and m.status::text='active' and m.dojo_id is not null
 and not public.is_active_super_admin(m.user_id) order by m.id limit 1;
grant select on revision_context to authenticated;
select set_config('test.revision_outbox',(select md5(coalesce(string_agg(to_jsonb(e)::text,E'\n' order by id),'')) from public.email_outbox e),true);
set local role authenticated;
select set_config('request.jwt.claim.sub',member::text,true) from revision_context;
do $$declare current_state jsonb;after_state jsonb;begin
 current_state:=public.get_member_wall_appearance(auth.uid());
 after_state:=public.save_my_wall_appearance('forest','dots',(current_state->>'version')::integer);
 begin perform public.save_my_wall_appearance('ocean','lines',(current_state->>'version')::integer);raise exception 'Stale appearance accepted';exception when sqlstate 'PT409' then null;end;
 if public.get_member_wall_appearance(auth.uid()) is distinct from after_state then raise exception 'Stale appearance altered saved state';end if;
 current_state:=public.get_my_wall_preferences();
 begin perform public.save_my_wall_preferences(false,(current_state->>'version')::integer+1);raise exception 'Stale birthday preference accepted';exception when sqlstate 'PT409' then null;end;
 if public.get_my_wall_preferences() is distinct from current_state then raise exception 'Stale preference altered saved state';end if;
 current_state:=public.get_my_wall_email_preference();
 begin perform public.save_my_wall_email_preference(false,(current_state->>'version')::integer+1);raise exception 'Stale email preference accepted';exception when sqlstate 'PT409' then null;end;
 if public.get_my_wall_email_preference() is distinct from current_state then raise exception 'Stale email preference altered state';end if;
end$$;
select set_config('request.jwt.claim.sub',administrator::text,true) from revision_context;
do $$declare ctx record;p jsonb;begin select * into ctx from revision_context;
 p:=public.publish_wall_post('fc060000-0000-4000-8000-000000000001','Revision test','Private synthetic text','2020-01-01',null,jsonb_build_array(jsonb_build_object('classId',ctx.class_id,'dojoId',ctx.dojo_id)),array[ctx.member]);
 perform set_config('test.revision_post',p->>'id',true);
 begin perform public.publish_wall_post('fc060000-0000-4000-8000-000000000001','Changed retry','Private synthetic text','2020-01-01',null,jsonb_build_array(jsonb_build_object('classId',ctx.class_id,'dojoId',ctx.dojo_id)),array[ctx.member]);raise exception 'Changed publish replay accepted';exception when sqlstate 'PT409' then null;end;
 begin perform public.revise_wall_event_time((p->>'id')::uuid,0,'2020-01-02');raise exception 'Stale event revision accepted';exception when sqlstate 'PT409' then null;end;
 if public.get_wall_post((p->>'id')::uuid) is distinct from p then raise exception 'Rejected request changed post';end if;
end$$;
select set_config('request.jwt.claim.sub',member::text,true) from revision_context;
do $$declare p uuid:=current_setting('test.revision_post')::uuid;c jsonb;before_state jsonb;begin
 c:=public.save_wall_comment(p,'fc060000-0000-4000-8000-000000000002',0,'First comment');
 begin perform public.save_wall_comment(p,'fc060000-0000-4000-8000-000000000002',0,'Changed creation');raise exception 'Changed comment creation accepted';exception when sqlstate 'PT409' then null;end;
 c:=public.save_wall_comment(p,(c->>'id')::uuid,1,'Second comment');
 before_state:=public.get_wall_comments(p);
 begin perform public.save_wall_comment(p,(c->>'id')::uuid,1,'Stale edit');raise exception 'Stale comment edit accepted';exception when sqlstate 'PT409' then null;end;
 begin perform public.delete_wall_comment(p,(c->>'id')::uuid,1);raise exception 'Stale delete accepted';exception when sqlstate 'PT409' then null;end;
 if public.get_wall_comments(p) is distinct from before_state then raise exception 'Rejected comment mutation changed content';end if;
 if not public.delete_wall_comment(p,(c->>'id')::uuid,2) then raise exception 'Current delete rejected';end if;
end$$;
reset role;
do $$begin
 if (select md5(coalesce(string_agg(to_jsonb(e)::text,E'\n' order by id),'')) from public.email_outbox e)<>current_setting('test.revision_outbox') then raise exception 'Outbox changed';end if;
end$$;
select 'WALL_REVISION_CONFLICT_ASSERTIONS_PASSED';
rollback;
