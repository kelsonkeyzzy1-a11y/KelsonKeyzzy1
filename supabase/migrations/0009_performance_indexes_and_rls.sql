begin;

create index if not exists fei_attachments_company_conversation_idx
  on public.fei_attachments(company_id,conversation_id);
create index if not exists fei_attachments_conversation_uploader_idx
  on public.fei_attachments(conversation_id,uploaded_by);
create index if not exists fei_attachments_message_scope_idx
  on public.fei_attachments(message_id,company_id,conversation_id);
create index if not exists fei_companies_created_by_idx
  on public.fei_companies(created_by);
create index if not exists fei_company_invites_company_idx
  on public.fei_company_invites(company_id);
create index if not exists fei_company_invites_invited_by_idx
  on public.fei_company_invites(invited_by);
create index if not exists fei_conversation_members_company_conversation_idx
  on public.fei_conversation_members(company_id,conversation_id);
create index if not exists fei_conversation_members_company_user_idx
  on public.fei_conversation_members(company_id,user_id);
create index if not exists fei_conversations_created_by_idx
  on public.fei_conversations(created_by);
create index if not exists fei_message_reactions_user_idx
  on public.fei_message_reactions(user_id);
create index if not exists fei_message_reads_user_idx
  on public.fei_message_reads(user_id);
create index if not exists fei_messages_company_conversation_idx
  on public.fei_messages(company_id,conversation_id);
create index if not exists fei_messages_conversation_sender_idx
  on public.fei_messages(conversation_id,sender_id);
create index if not exists fei_messages_reply_scope_idx
  on public.fei_messages(reply_to_id,company_id,conversation_id);

drop policy if exists fei_departments_admin_manage on public.fei_departments;
create policy fei_departments_admin_insert on public.fei_departments
for insert to authenticated
with check(private.fei_has_company_role(company_id,array['owner','admin']));
create policy fei_departments_admin_update on public.fei_departments
for update to authenticated
using(private.fei_has_company_role(company_id,array['owner','admin']))
with check(private.fei_has_company_role(company_id,array['owner','admin']));
create policy fei_departments_admin_delete on public.fei_departments
for delete to authenticated
using(private.fei_has_company_role(company_id,array['owner','admin']));
grant delete on public.fei_departments to authenticated;

drop policy if exists fei_invites_admin_insert on public.fei_company_invites;

drop policy if exists fei_profiles_select on public.fei_profiles;
create policy fei_profiles_select on public.fei_profiles for select to authenticated
using (id=(select auth.uid()) or exists (
  select 1 from public.fei_company_members a join public.fei_company_members b on b.company_id=a.company_id
  where a.user_id=(select auth.uid()) and a.status='active' and b.user_id=fei_profiles.id and b.status='active'
));

drop policy if exists fei_profiles_insert on public.fei_profiles;
create policy fei_profiles_insert on public.fei_profiles for insert to authenticated
with check(id=(select auth.uid()));

drop policy if exists fei_profiles_update on public.fei_profiles;
create policy fei_profiles_update on public.fei_profiles for update to authenticated
using(id=(select auth.uid())) with check(id=(select auth.uid()));

drop policy if exists fei_messages_insert on public.fei_messages;
create policy fei_messages_insert on public.fei_messages for insert to authenticated
with check(sender_id=(select auth.uid()) and private.fei_is_conversation_member(conversation_id));

drop policy if exists fei_reads_insert on public.fei_message_reads;
create policy fei_reads_insert on public.fei_message_reads for insert to authenticated
with check(user_id=(select auth.uid()) and exists(
  select 1 from public.fei_messages m where m.id=message_id and private.fei_is_conversation_member(m.conversation_id)
));

drop policy if exists fei_reads_update on public.fei_message_reads;
create policy fei_reads_update on public.fei_message_reads for update to authenticated
using(user_id=(select auth.uid()) and exists(
  select 1 from public.fei_messages m where m.id=message_id and private.fei_is_conversation_member(m.conversation_id)
))
with check(user_id=(select auth.uid()) and exists(
  select 1 from public.fei_messages m where m.id=message_id and private.fei_is_conversation_member(m.conversation_id)
));

drop policy if exists fei_reactions_insert on public.fei_message_reactions;
create policy fei_reactions_insert on public.fei_message_reactions for insert to authenticated
with check(user_id=(select auth.uid()) and exists(
  select 1 from public.fei_messages m where m.id=message_id and private.fei_is_conversation_member(m.conversation_id)
));

drop policy if exists fei_reactions_delete on public.fei_message_reactions;
create policy fei_reactions_delete on public.fei_message_reactions for delete to authenticated
using(user_id=(select auth.uid()) and exists(
  select 1 from public.fei_messages m where m.id=message_id and private.fei_is_conversation_member(m.conversation_id)
));

drop policy if exists fei_attachments_insert on public.fei_attachments;
create policy fei_attachments_insert on public.fei_attachments for insert to authenticated
with check(uploaded_by=(select auth.uid()) and private.fei_is_conversation_member(conversation_id));

drop policy if exists fei_attachments_delete on public.fei_attachments;
create policy fei_attachments_delete on public.fei_attachments for delete to authenticated
using(
  uploaded_by=(select auth.uid())
  or private.fei_has_company_role(company_id,array['owner','admin'])
);

commit;