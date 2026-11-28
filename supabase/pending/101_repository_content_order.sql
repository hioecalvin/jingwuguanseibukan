-- Atomic ordering only: never change video identity, status or class placement.
begin;
create schema repository_order_private;
revoke all on schema repository_order_private from public, anon, authenticated, service_role;
create table repository_order_private.audit (
  id bigint generated always as identity primary key,
  actor_id uuid not null,
  class_id uuid not null,
  rank_id uuid not null,
  sub_rank_id uuid not null,
  previous_order jsonb not null,
  ordered_ids uuid[] not null,
  created_at timestamptz not null default now()
);
alter table repository_order_private.audit enable row level security;
revoke all on all tables in schema repository_order_private from public, anon, authenticated, service_role;

create function public.reorder_repository_content(
  target_class uuid, target_rank uuid, target_sub_rank uuid,
  ordered_ids uuid[], expected_order jsonb
) returns void language plpgsql security definer set search_path = pg_catalog as $$
declare current_order jsonb; current_count integer; actor uuid := auth.uid();
begin
  if current_setting('transaction_isolation') <> 'read committed' then
    raise exception using errcode='40001', message='Reload this tier before reordering';
  end if;
  if actor is null or not coalesce(public.is_repository_uploader(target_class, actor), false) then
    raise exception using errcode='42501', message='Repository upload access is required';
  end if;
  if not exists(select 1 from public.ranks r join public.sub_ranks s on s.rank_id=r.id
    where r.id=target_rank and r.class_id=target_class and s.id=target_sub_rank) then
    raise exception using errcode='22023', message='Choose a valid class, rank and tier';
  end if;
  if ordered_ids is null or cardinality(ordered_ids)<1 or cardinality(ordered_ids)>2000
    or array_ndims(ordered_ids)<>1 or array_position(ordered_ids,null) is not null
    or jsonb_typeof(expected_order) is distinct from 'object'
    or (select count(distinct id) from unnest(ordered_ids) id)<>cardinality(ordered_ids) then
    raise exception using errcode='22023', message='Invalid repository order';
  end if;
  -- Include legacy create/delete/update writers: their row-exclusive lock conflicts
  -- with this short transaction, so the complete tier cannot change during validation.
  lock table public.content in share row exclusive mode;
  if not coalesce(public.is_repository_uploader(target_class, actor), false) then
    raise exception using errcode='42501', message='Repository upload access changed';
  end if;
  select coalesce(jsonb_object_agg(c.id::text,c.sort_order),'{}'::jsonb),count(*)
    into current_order,current_count from public.content c
    where c.class_id=target_class and c.rank_id=target_rank and c.sub_rank_id=target_sub_rank;
  if current_order is distinct from expected_order then
    raise exception using errcode='40001', message='Content changed. Reload this tier before reordering';
  end if;
  if current_count<>cardinality(ordered_ids) or exists(
    select 1 from unnest(ordered_ids) id where not(current_order ? id::text)
  ) then
    raise exception using errcode='22023', message='The order must include every item in this tier exactly once';
  end if;
  if not exists(select 1 from unnest(ordered_ids) with ordinality as desired(id,position)
    join public.content c on c.id=desired.id where c.sort_order is distinct from desired.position::integer) then return; end if;
  update public.content c set sort_order=desired.position::integer,updated_at=now()
    from unnest(ordered_ids) with ordinality as desired(id,position) where c.id=desired.id;
  insert into repository_order_private.audit(actor_id,class_id,rank_id,sub_rank_id,previous_order,ordered_ids)
    values(actor,target_class,target_rank,target_sub_rank,current_order,ordered_ids);
end;
$$;
alter function public.reorder_repository_content(uuid,uuid,uuid,uuid[],jsonb) owner to postgres;
revoke all on function public.reorder_repository_content(uuid,uuid,uuid,uuid[],jsonb) from public,anon,authenticated,service_role;
grant execute on function public.reorder_repository_content(uuid,uuid,uuid,uuid[],jsonb) to authenticated;
commit;
