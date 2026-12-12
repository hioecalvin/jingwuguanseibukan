-- Disable attendance recording and manual training-date edits; retain history.
-- Existing scoped read-only totals/history, schedules and enrollment stay intact.
begin;
set local lock_timeout='5s';
set local statement_timeout='30s';
revoke all on function
 public.save_training_session(uuid,uuid,date,text,integer,uuid[],integer),
 public.save_training_session_with_instructor(uuid,uuid,date,text,integer,uuid[],integer,uuid),
 public.set_membership_last_training_session(uuid,date),
 public.training_set_manual_legacy(uuid,date),
 public.mark_membership_trained_today(uuid)
 from public,anon,authenticated,service_role;
do $$declare signature text;begin
 foreach signature in array array[
  'public.save_training_session(uuid,uuid,date,text,integer,uuid[],integer)',
  'public.save_training_session_with_instructor(uuid,uuid,date,text,integer,uuid[],integer,uuid)',
  'public.set_membership_last_training_session(uuid,date)',
  'public.training_set_manual_legacy(uuid,date)',
  'public.mark_membership_trained_today(uuid)'
 ] loop
  if has_function_privilege('anon',signature,'EXECUTE')
   or has_function_privilege('authenticated',signature,'EXECUTE')
   or has_function_privilege('service_role',signature,'EXECUTE') then
   raise exception 'Training writer remains accessible: %',signature;
  end if;
 end loop;
 if has_schema_privilege('anon','training_private','USAGE')
  or has_schema_privilege('authenticated','training_private','USAGE')
  or has_schema_privilege('service_role','training_private','USAGE') then
  raise exception 'Private training storage is exposed';
 end if;
end$$;
commit;
