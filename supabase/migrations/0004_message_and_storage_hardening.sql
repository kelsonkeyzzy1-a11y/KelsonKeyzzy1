begin;

drop policy if exists fei_messages_update_own on public.fei_messages;
revoke update on public.fei_messages from authenticated;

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
  if not public.fei_is_conversation_member(v_message.conversation_id) then raise exception 'Conversation membership required'; end if;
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
     and not public.fei_has_company_role(v_message.company_id,array['owner','admin']) then
    raise exception 'Insufficient permissions';
  end if;
  if v_message.sender_id=auth.uid()
     and not public.fei_is_conversation_member(v_message.conversation_id) then
    raise exception 'Conversation membership required';
  end if;
  update public.fei_messages
    set body='Esta mensagem foi eliminada.',deleted_at=now(),edited_at=null
    where id=p_message_id;
end;
$$;

revoke all on function public.fei_edit_message(uuid,text) from public, anon;
revoke all on function public.fei_delete_message(uuid) from public, anon;
grant execute on function public.fei_edit_message(uuid,text) to authenticated;
grant execute on function public.fei_delete_message(uuid) to authenticated;

drop policy if exists fei_storage_select on storage.objects;
drop policy if exists fei_storage_insert on storage.objects;
create policy fei_storage_select on storage.objects for select to authenticated
using (
  bucket_id='fei-company-files'
  and split_part(name,'/',1) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
  and split_part(name,'/',2) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
  and exists (
    select 1 from public.fei_conversations c
    where c.id=split_part(name,'/',2)::uuid
      and c.company_id=split_part(name,'/',1)::uuid
      and public.fei_is_conversation_member(c.id)
  )
);
create policy fei_storage_insert on storage.objects for insert to authenticated
with check (
  bucket_id='fei-company-files'
  and split_part(name,'/',1) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
  and split_part(name,'/',2) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
  and exists (
    select 1 from public.fei_conversations c
    where c.id=split_part(name,'/',2)::uuid
      and c.company_id=split_part(name,'/',1)::uuid
      and public.fei_is_conversation_member(c.id)
  )
);

commit;