begin;

create schema if not exists private;

alter function public.fei_is_active_member(uuid) set schema private;
alter function public.fei_has_company_role(uuid,text[]) set schema private;
alter function public.fei_is_conversation_member(uuid) set schema private;
alter function public.can_see(text) set schema private;
alter function public.is_ap() set schema private;
alter function public.is_ok() set schema private;

create or replace function private.can_see(c text)
returns boolean language sql stable security definer
set search_path = ''
as $$
  select private.is_ok() and (
    c='geral'
    or private.is_ap()
    or (c in('marketing','design','dev','adm') and (
      c=(select p.area from public.profiles p where p.id=auth.uid())
      or (select p.area from public.profiles p where p.id=auth.uid())='adm'
    ))
    or (c like 'dm\_%' and position(auth.uid()::text in c)>0)
  );
$$;

create or replace function public.approve(target uuid)
returns void language plpgsql security definer
set search_path = ''
as $$
begin
  if not private.is_ap() then raise exception 'negado'; end if;
  update public.profiles set approved=true where id=target;
end;
$$;

create or replace function public.reject(target uuid)
returns void language plpgsql security definer
set search_path = ''
as $$
begin
  if not private.is_ap() then raise exception 'negado'; end if;
  delete from auth.users
   where id=target
     and not exists(select 1 from public.profiles where id=target and is_approver);
end;
$$;

create or replace function public.fei_create_conversation(
  p_company_id uuid,p_type text,p_title text,p_member_ids uuid[] default '{}'
)
returns uuid language plpgsql security definer
set search_path = ''
as $$
declare
  v_id uuid;
  v_members uuid[];
  v_user uuid := auth.uid();
  v_target_count integer;
begin
  if v_user is null then raise exception 'Authentication required'; end if;
  if p_type not in ('direct','group') then raise exception 'Invalid conversation type'; end if;
  if not private.fei_is_active_member(p_company_id) then raise exception 'Active company membership required'; end if;
  if p_type='group' and length(trim(coalesce(p_title,''))) not between 1 and 120 then raise exception 'Group title required'; end if;
  select array_agg(distinct x) into v_members
  from unnest(coalesce(p_member_ids,'{}'::uuid[]) || array[v_user]) x;
  select count(*) into v_target_count from unnest(v_members) x;
  if p_type='direct' and v_target_count <> 2 then raise exception 'Direct conversations require exactly two participants'; end if;
  if p_type='group' and v_target_count < 2 then raise exception 'Groups require at least two participants'; end if;
  if exists (
    select 1 from unnest(v_members) x
    where not exists (
      select 1 from public.fei_company_members m
      where m.company_id=p_company_id and m.user_id=x and m.status='active'
    )
  ) then raise exception 'Every participant must be an active member of this company'; end if;
  insert into public.fei_conversations(company_id,type,title,created_by)
    values(p_company_id,p_type,nullif(trim(coalesce(p_title,'')),''),v_user)
    returning id into v_id;
  insert into public.fei_conversation_members(company_id,conversation_id,user_id)
    select p_company_id,v_id,x from unnest(v_members) x;
  return v_id;
end;
$$;

create or replace function public.fei_edit_message(p_message_id uuid,p_body text)
returns void language plpgsql security definer
set search_path = ''
as $$
declare v_message public.fei_messages%rowtype;
begin
  if auth.uid() is null then raise exception 'Authentication required'; end if;
  if length(trim(coalesce(p_body,''))) not between 1 and 20000 then raise exception 'Invalid message body'; end if;
  select * into v_message from public.fei_messages where id=p_message_id for update;
  if not found then raise exception 'Message not found'; end if;
  if v_message.sender_id<>auth.uid() then raise exception 'Only the sender can edit this message'; end if;
  if not private.fei_is_conversation_member(v_message.conversation_id) then raise exception 'Conversation membership required'; end if;
  if v_message.deleted_at is not null then raise exception 'Deleted messages cannot be edited'; end if;
  update public.fei_messages set body=trim(p_body),edited_at=now() where id=p_message_id;
end;
$$;

create or replace function public.fei_delete_message(p_message_id uuid)
returns void language plpgsql security definer
set search_path = ''
as $$
declare v_message public.fei_messages%rowtype;
begin
  if auth.uid() is null then raise exception 'Authentication required'; end if;
  select * into v_message from public.fei_messages where id=p_message_id for update;
  if not found then raise exception 'Message not found'; end if;
  if v_message.sender_id<>auth.uid()
     and not private.fei_has_company_role(v_message.company_id,array['owner','admin']) then
    raise exception 'Insufficient permissions';
  end if;
  if v_message.sender_id=auth.uid()
     and not private.fei_is_conversation_member(v_message.conversation_id) then
    raise exception 'Conversation membership required';
  end if;
  update public.fei_messages
    set body='Esta mensagem foi eliminada.',deleted_at=now(),edited_at=null
    where id=p_message_id;
end;
$$;

revoke all on schema private from public, anon;
grant usage on schema private to authenticated;
grant execute on function private.fei_is_active_member(uuid) to authenticated;
grant execute on function private.fei_has_company_role(uuid,text[]) to authenticated;
grant execute on function private.fei_is_conversation_member(uuid) to authenticated;
grant execute on function private.can_see(text) to authenticated;
grant execute on function private.is_ap() to authenticated;
grant execute on function private.is_ok() to authenticated;

revoke all on function public.fei_create_conversation(uuid,text,text,uuid[]) from public,anon;
grant execute on function public.fei_create_conversation(uuid,text,text,uuid[]) to authenticated;
revoke all on function public.fei_edit_message(uuid,text) from public,anon;
grant execute on function public.fei_edit_message(uuid,text) to authenticated;
revoke all on function public.fei_delete_message(uuid) from public,anon;
grant execute on function public.fei_delete_message(uuid) to authenticated;

commit;