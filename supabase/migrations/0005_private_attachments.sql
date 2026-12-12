begin;

create table public.fei_attachments (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null,
  conversation_id uuid not null,
  message_id uuid not null,
  uploaded_by uuid not null,
  storage_path text not null unique,
  file_name text not null,
  mime_type text not null default 'application/octet-stream',
  size_bytes bigint not null check (size_bytes between 1 and 5242880),
  created_at timestamptz not null default now(),
  foreign key(company_id,conversation_id)
    references public.fei_conversations(company_id,id) on delete cascade,
  foreign key(message_id,company_id,conversation_id)
    references public.fei_messages(id,company_id,conversation_id) on delete cascade,
  foreign key(conversation_id,uploaded_by)
    references public.fei_conversation_members(conversation_id,user_id) on delete cascade
);

create index fei_attachments_conversation_idx
  on public.fei_attachments(conversation_id,created_at desc);

alter table public.fei_attachments enable row level security;

create policy fei_attachments_select on public.fei_attachments
for select to authenticated
using(public.fei_is_conversation_member(conversation_id));

create policy fei_attachments_insert on public.fei_attachments
for insert to authenticated
with check(
  uploaded_by=auth.uid()
  and public.fei_is_conversation_member(conversation_id)
);

create policy fei_attachments_delete on public.fei_attachments
for delete to authenticated
using(
  uploaded_by=auth.uid()
  or public.fei_has_company_role(company_id,array['owner','admin'])
);

grant select,insert,delete on public.fei_attachments to authenticated;

commit;