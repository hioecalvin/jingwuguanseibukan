-- LOCAL CANDIDATE ONLY. Separate from the frozen walls package; not a numbered migration.
begin;
create schema class_learning_private;
revoke all on schema class_learning_private from public,anon,authenticated,service_role;
create table class_learning_private.information (
 class_id uuid primary key references public.classes(id), description text not null check(length(description)<=12000),
 revision integer not null default 1 check(revision>0), updated_at timestamptz not null default now()
);
create table class_learning_private.dictionary (
 id uuid primary key default gen_random_uuid(), class_id uuid not null references public.classes(id),
 language text not null check(language in('japanese','chinese')),
 script text not null check(length(btrim(script)) between 1 and 300),
 pronunciation text not null check(length(btrim(pronunciation)) between 1 and 500),
 bahasa text not null check(length(btrim(bahasa)) between 1 and 4000),
 status text not null check(status in('draft','published','archived')),
 revision integer not null default 1 check(revision>0), updated_at timestamptz not null default now()
);
create index dictionary_class_page on class_learning_private.dictionary(class_id,id);
create table class_learning_private.audit (
 id bigint generated always as identity primary key, actor uuid not null, class_id uuid not null,
 resource text not null, resource_id uuid not null, before_value jsonb, after_value jsonb not null,
 recorded_at timestamptz not null default now()
);
alter table class_learning_private.information enable row level security;
alter table class_learning_private.dictionary enable row level security;
alter table class_learning_private.audit enable row level security;
revoke all on all tables in schema class_learning_private from public,anon,authenticated,service_role;
revoke all on all sequences in schema class_learning_private from public,anon,authenticated,service_role;
create function class_learning_private.can_manage(target_class uuid) returns boolean
language sql stable security definer set search_path=pg_catalog as $$
 select coalesce(public.is_active_app_user(auth.uid()),false) and (
  coalesce(public.is_active_super_admin(auth.uid()),false) or exists(
   select from public.dojo_admin_assignments a
   where a.user_id=auth.uid() and a.active and a.class_id=target_class))
$$;
create function class_learning_private.enrolled(target_class uuid) returns boolean
language sql stable security definer set search_path=pg_catalog as $$
 select coalesce(public.is_active_app_user(auth.uid()),false) and exists(
  select from public.class_memberships m where m.user_id=auth.uid() and m.class_id=target_class and m.status::text in('active','inactive','break','break_1','break_2'))
$$;
create function public.get_class_learning_context(target_class uuid) returns jsonb
language plpgsql stable security definer set search_path=pg_catalog as $$
declare result jsonb;
begin
 if not coalesce(public.is_active_app_user(auth.uid()),false) then raise exception using errcode='42501',message='Sign in required';end if;
 select jsonb_build_object('id',c.id,'name',c.name,'active',c.is_active,
  'description',coalesce(i.description,''),'revision',coalesce(i.revision,0),
  'enrolled',class_learning_private.enrolled(c.id),'can_manage',class_learning_private.can_manage(c.id)) into result
 from public.classes c left join class_learning_private.information i on i.class_id=c.id
 where c.id=target_class and (c.is_active or class_learning_private.enrolled(c.id) or class_learning_private.can_manage(c.id));
 if result is null then raise exception using errcode='42501',message='Class unavailable';end if;
 return result;
end$$;
create function public.get_dictionary_management_classes() returns jsonb
language plpgsql stable security definer set search_path=pg_catalog as $$
declare result jsonb;
begin
 if not coalesce(public.is_active_app_user(auth.uid()),false) then raise exception using errcode='42501',message='Sign in required';end if;
 select coalesce(jsonb_agg(jsonb_build_object('id',c.id,'name',c.name) order by c.name,c.id),'[]'::jsonb) into result
 from public.classes c where class_learning_private.can_manage(c.id);
 return result;
end$$;
create function public.get_class_dictionary(target_class uuid,search_text text default '',entry_language text default null,
 before_id uuid default null,page_size integer default 25,include_unpublished boolean default false) returns jsonb
language plpgsql stable security definer set search_path=pg_catalog as $$
declare manage boolean;items jsonb;more boolean;
begin
 manage:=class_learning_private.can_manage(target_class);
 if not manage and not class_learning_private.enrolled(target_class) then raise exception using errcode='42501',message='Class enrollment required';end if;
 if search_text is null or length(search_text)>200 or page_size is null or page_size not between 1 and 50
  or (entry_language is not null and entry_language not in('japanese','chinese')) or include_unpublished is null then
  raise exception using errcode='22023',message='Invalid dictionary filter';end if;
 if include_unpublished and not manage then raise exception using errcode='42501',message='Administrative access required';end if;
 with page as (
 select d.*,row_number() over(order by d.id) n from class_learning_private.dictionary d
 where d.class_id=target_class and (d.status='published' or (manage and include_unpublished))
 and (entry_language is null or d.language=entry_language) and (before_id is null or d.id>before_id)
 and (btrim(search_text)='' or strpos(lower(d.script||' '||d.pronunciation||' '||d.bahasa),lower(btrim(search_text)))>0)
 order by d.id limit page_size+1)
 select coalesce(jsonb_agg((to_jsonb(p)-'n')||jsonb_build_object('martial_arts',jsonb_build_array(jsonb_build_object('id',c.id,'name',c.name))) order by p.id) filter(where n<=page_size),'[]'::jsonb),count(*)>page_size
 into items,more from page p join public.classes c on c.id=p.class_id;
 return jsonb_build_object('items',items,'next_cursor',case when more then jsonb_build_object('id',items->(jsonb_array_length(items)-1)->'id') end,'can_manage',manage);
end$$;
create function class_learning_private.lock_manager(target_class uuid) returns void
language plpgsql security definer set search_path=pg_catalog as $$
begin
 perform 1 from public.profiles where id=auth.uid() for share;
 perform 1 from public.dojo_admin_assignments where user_id=auth.uid() and class_id=target_class for share;
 if not class_learning_private.can_manage(target_class) then raise exception using errcode='42501',message='Assigned Dojo Admin or Super Admin required';end if;
end$$;
create function public.save_class_description(target_class uuid,expected_revision integer,new_description text) returns jsonb
language plpgsql security definer set search_path=pg_catalog as $$
declare old_row class_learning_private.information;new_row class_learning_private.information;
begin
 perform class_learning_private.lock_manager(target_class);
 if new_description is null or length(new_description)>12000 or expected_revision is null or expected_revision<0 then raise exception using errcode='22023',message='Invalid class description';end if;
 -- Lock parent to serialize initial creation as well as later edits.
 perform 1 from public.classes where id=target_class for update;
 if not found then raise exception using errcode='22023',message='Class unavailable';end if;
 select * into old_row from class_learning_private.information where class_id=target_class for update;
 if coalesce(old_row.revision,0)<>expected_revision then raise exception using errcode='PT409',message='Description changed; reload before saving';end if;
 insert into class_learning_private.information(class_id,description,revision) values(target_class,btrim(new_description),1)
 on conflict(class_id) do update set description=excluded.description,revision=class_learning_private.information.revision+1,updated_at=now() returning * into new_row;
 insert into class_learning_private.audit(actor,class_id,resource,resource_id,before_value,after_value)
 values(auth.uid(),target_class,'description',target_class,to_jsonb(old_row),to_jsonb(new_row));
 return to_jsonb(new_row);
end$$;
create function public.save_class_dictionary_entry(target_class uuid,entry_id uuid,expected_revision integer,
 entry_language text,entry_script text,entry_pronunciation text,entry_bahasa text,entry_status text) returns jsonb
language plpgsql security definer set search_path=pg_catalog as $$
declare old_row class_learning_private.dictionary;new_row class_learning_private.dictionary;
begin
 perform class_learning_private.lock_manager(target_class);
 if entry_language is null or entry_language not in('japanese','chinese') or entry_status is null or entry_status not in('draft','published','archived')
 or entry_script is null or length(btrim(entry_script)) not between 1 and 300 or entry_pronunciation is null or length(btrim(entry_pronunciation)) not between 1 and 500
 or entry_bahasa is null or length(btrim(entry_bahasa)) not between 1 and 4000 then raise exception using errcode='22023',message='Invalid dictionary entry';end if;
 if entry_id is null then
  if expected_revision is not null then raise exception using errcode='22023',message='New entry cannot have a revision';end if;
  insert into class_learning_private.dictionary(class_id,language,script,pronunciation,bahasa,status)
  values(target_class,entry_language,btrim(entry_script),btrim(entry_pronunciation),btrim(entry_bahasa),entry_status) returning * into new_row;
 else
  select * into old_row from class_learning_private.dictionary where id=entry_id and class_id=target_class for update;
  if not found then raise exception using errcode='42501',message='Entry unavailable';end if;
  if expected_revision is null or old_row.revision<>expected_revision then raise exception using errcode='PT409',message='Entry changed; reload before saving';end if;
  update class_learning_private.dictionary set language=entry_language,script=btrim(entry_script),pronunciation=btrim(entry_pronunciation),bahasa=btrim(entry_bahasa),status=entry_status,revision=revision+1,updated_at=now()
  where id=entry_id returning * into new_row;
 end if;
 insert into class_learning_private.audit(actor,class_id,resource,resource_id,before_value,after_value)
 values(auth.uid(),target_class,'dictionary',new_row.id,to_jsonb(old_row),to_jsonb(new_row));
 return to_jsonb(new_row);
end$$;
revoke all on all functions in schema class_learning_private from public,anon,authenticated,service_role;
revoke all on function public.get_class_learning_context(uuid),public.get_dictionary_management_classes(),public.get_class_dictionary(uuid,text,text,uuid,integer,boolean),public.save_class_description(uuid,integer,text),public.save_class_dictionary_entry(uuid,uuid,integer,text,text,text,text,text) from public,anon,authenticated,service_role;
grant execute on function public.get_class_learning_context(uuid),public.get_dictionary_management_classes(),public.get_class_dictionary(uuid,text,text,uuid,integer,boolean),public.save_class_description(uuid,integer,text),public.save_class_dictionary_entry(uuid,uuid,integer,text,text,text,text,text) to authenticated;
commit;
