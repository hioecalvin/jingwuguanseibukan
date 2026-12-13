-- LOCAL DESIGN ONLY. Pin current hosted definitions before any rollout.
-- Historical saved baseline: September 29 definitions / October 8 matching hashes.
-- Requires community_wall_publication and the canonical active-identity helpers.
begin;
do $$declare item record;begin
 for item in select * from (values
  ('public.get_my_notifications(boolean,integer)','4ff6f2b0165a3d4d1ed5f996fb8a598a'),
  ('public.get_my_unread_notification_count()','0e2a6ad57f72d3f4a4cce5ec0d4129c3'),
  ('public.mark_notification_read(uuid)','1707ff18d60e780d8a63ce6b42c6d327'),
  ('public.mark_all_notifications_read()','aa509afd8379faa2b35054957636069d')
 ) baseline(signature,expected_hash) loop
  if to_regprocedure(item.signature) is null
   -- psql normalizes CRLF in the saved body. No SQL content/whitespace is removed.
   or md5(replace(pg_get_functiondef(to_regprocedure(item.signature)),E'\r\n',E'\n'))<>item.expected_hash then
   raise exception 'Notification routine baseline mismatch: %',item.signature;
  end if;
 end loop;
end$$;

create function community_private.notification_visible(owner_id uuid,ref_type text,ref_id uuid) returns boolean
language sql stable security definer set search_path=pg_catalog as $$
 select owner_id=auth.uid() and coalesce(public.is_active_app_user(auth.uid()),false)
  and (ref_type is distinct from 'announcement' or public.wall_allows_announcement_read(ref_id));
$$;
revoke all on function community_private.notification_visible(uuid,text,uuid) from public,anon,authenticated,service_role;

create or replace function public.get_my_notifications(unread_only boolean default false,result_limit integer default 50)
returns table(notification_id uuid,notification_type text,title text,message text,reference_type text,reference_id uuid,
 metadata jsonb,is_read boolean,read_at timestamptz,created_at timestamptz)
language plpgsql stable security definer set search_path=pg_catalog as $$
begin
 if not coalesce(public.is_active_app_user(auth.uid()),false) then
  raise exception using errcode='42501',message='Active account required';end if;
 return query select n.id,n.notification_type,n.title,n.message,n.reference_type,n.reference_id,n.metadata,n.is_read,n.read_at,n.created_at
 from public.notifications n
 where community_private.notification_visible(n.user_id,n.reference_type,n.reference_id)
  and (unread_only=false or n.is_read=false)
 order by n.created_at desc,n.id desc
 limit greatest(least(coalesce(result_limit,50),100),1);
end$$;

create or replace function public.get_my_unread_notification_count() returns integer
language sql stable security definer set search_path=pg_catalog as $$
 select count(*)::integer from public.notifications n where not n.is_read
  and community_private.notification_visible(n.user_id,n.reference_type,n.reference_id);
$$;

create or replace function public.mark_notification_read(target_notification_id uuid) returns void
language plpgsql security definer set search_path=pg_catalog as $$
begin
 if not coalesce(public.is_active_app_user(auth.uid()),false) then
  raise exception using errcode='42501',message='Active account required';end if;
 update public.notifications n set is_read=true,read_at=coalesce(n.read_at,now())
 where n.id=target_notification_id and community_private.notification_visible(n.user_id,n.reference_type,n.reference_id);
 if not found then raise exception 'Notification not found';end if;
end$$;

create or replace function public.mark_all_notifications_read() returns integer
language plpgsql security definer set search_path=pg_catalog as $$
declare changed_count integer;begin
 if not coalesce(public.is_active_app_user(auth.uid()),false) then
  raise exception using errcode='42501',message='Active account required';end if;
 update public.notifications n set is_read=true,read_at=now() where not n.is_read
  and community_private.notification_visible(n.user_id,n.reference_type,n.reference_id);
 get diagnostics changed_count=row_count;return changed_count;
end$$;
revoke all on function public.get_my_notifications(boolean,integer),public.get_my_unread_notification_count(),
 public.mark_notification_read(uuid),public.mark_all_notifications_read() from public,anon,authenticated,service_role;
grant execute on function public.get_my_notifications(boolean,integer),public.get_my_unread_notification_count(),
 public.mark_notification_read(uuid),public.mark_all_notifications_read() to authenticated,service_role;
commit;
