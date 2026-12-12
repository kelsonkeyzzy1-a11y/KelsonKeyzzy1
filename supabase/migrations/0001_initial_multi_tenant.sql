-- FEI Actions Company: initial multi-tenant schema.
-- Review and test in a disposable Supabase project before production use.
begin;

create extension if not exists pgcrypto;

create type public.company_role as enum ('owner', 'admin', 'manager', 'member');
create type public.membership_status as enum ('invited', 'active', 'suspended');
create type public.conversation_type as enum ('direct', 'group');

create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text not null default '',
  avatar_url text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.companies (
  id uuid primary key default gen_random_uuid(),
  name text not null check (length(trim(name)) between 2 and 120),
  slug text not null unique check (slug ~ '^[a-z0-9][a-z0-9-]{1,62}$'),
  created_by uuid not null references auth.users(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.company_members (
  company_id uuid not null references public.companies(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  role public.company_role not null default 'member',
  status public.membership_status not null default 'invited',
  department_id uuid,
  joined_at timestamptz,
  created_at timestamptz not null default now(),
  primary key (company_id, user_id)
);

create table public.departments (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete cascade,
  name text not null check (length(trim(name)) between 1 and 100),
  created_at timestamptz not null default now(),
  unique (company_id, name),
  unique (company_id, id)
);

alter table public.company_members
  add constraint company_members_department_fk
  foreign key (company_id, department_id)
  references public.departments(company_id, id)
  on delete set null (department_id);

create table public.company_invites (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete cascade,
  email text not null,
  role public.company_role not null default 'member' check (role <> 'owner'),
  token_hash text not null unique,
  invited_by uuid not null references auth.users(id),
  expires_at timestamptz not null,
  accepted_at timestamptz,
  created_at timestamptz not null default now()
);

create table public.conversations (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete cascade,
  type public.conversation_type not null,
  title text,
  created_by uuid not null references auth.users(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (company_id, id),
  check (type <> 'group' or (title is not null and length(trim(title)) between 1 and 120))
);

create table public.conversation_members (
  conversation_id uuid not null references public.conversations(id) on delete cascade,
  company_id uuid not null,
  user_id uuid not null,
  joined_at timestamptz not null default now(),
  last_read_at timestamptz,
  primary key (conversation_id, user_id),
  foreign key (company_id, conversation_id)
    references public.conversations(company_id, id) on delete cascade,
  foreign key (company_id, user_id)
    references public.company_members(company_id, user_id) on delete cascade
);

create table public.messages (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null,
  conversation_id uuid not null,
  sender_id uuid not null,
  body text not null default '' check (length(body) <= 20000),
  reply_to_id uuid,
  edited_at timestamptz,
  deleted_at timestamptz,
  created_at timestamptz not null default now(),
  foreign key (company_id, conversation_id)
    references public.conversations(company_id, id) on delete cascade,
  foreign key (conversation_id, sender_id)
    references public.conversation_members(conversation_id, user_id),
  foreign key (reply_to_id)
    references public.messages(id) on delete set null,
  check (length(body) > 0 or reply_to_id is not null)
);

create table public.message_reads (
  message_id uuid not null references public.messages(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  read_at timestamptz not null default now(),
  primary key (message_id, user_id)
);

create table public.message_reactions (
  message_id uuid not null references public.messages(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  reaction text not null check (reaction in ('👍','❤️','😂','😮','😢','🙏')),
  created_at timestamptz not null default now(),
  primary key (message_id, user_id, reaction)
);

create index company_members_user_status_idx on public.company_members(user_id, status);
create index conversations_company_updated_idx on public.conversations(company_id, updated_at desc);
create index conversation_members_user_idx on public.conversation_members(user_id, conversation_id);
create index messages_conversation_created_idx on public.messages(conversation_id, created_at desc);
create index company_invites_email_idx on public.company_invites(lower(email));

create or replace function public.is_active_company_member(p_company_id uuid)
returns boolean
language sql stable security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.company_members cm
    where cm.company_id = p_company_id
      and cm.user_id = (select auth.uid())
      and cm.status = 'active'
  );
$$;

create or replace function public.has_company_role(p_company_id uuid, p_roles public.company_role[])
returns boolean
language sql stable security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.company_members cm
    where cm.company_id = p_company_id
      and cm.user_id = (select auth.uid())
      and cm.status = 'active'
      and cm.role = any(p_roles)
  );
$$;

create or replace function public.is_conversation_member(p_conversation_id uuid)
returns boolean
language sql stable security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.conversation_members cm
    join public.company_members m
      on m.company_id = cm.company_id and m.user_id = cm.user_id
    where cm.conversation_id = p_conversation_id
      and cm.user_id = (select auth.uid())
      and m.status = 'active'
  );
$$;

create or replace function public.create_company(p_name text, p_slug text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_company_id uuid;
  v_user_id uuid := auth.uid();
begin
  if v_user_id is null then
    raise exception 'Authentication required';
  end if;
  if length(trim(coalesce(p_name, ''))) not between 2 and 120 then
    raise exception 'Invalid company name';
  end if;
  if coalesce(p_slug, '') !~ '^[a-z0-9][a-z0-9-]{1,62}$' then
    raise exception 'Invalid company slug';
  end if;

  insert into public.companies(name, slug, created_by)
  values (trim(p_name), p_slug, v_user_id)
  returning id into v_company_id;

  insert into public.company_members(company_id, user_id, role, status, joined_at)
  values (v_company_id, v_user_id, 'owner', 'active', now());

  return v_company_id;
end;
$$;

revoke all on function public.is_active_company_member(uuid) from public;
revoke all on function public.has_company_role(uuid, public.company_role[]) from public;
revoke all on function public.is_conversation_member(uuid) from public;
revoke all on function public.create_company(text, text) from public;
grant execute on function public.is_active_company_member(uuid) to authenticated;
grant execute on function public.has_company_role(uuid, public.company_role[]) to authenticated;
grant execute on function public.is_conversation_member(uuid) to authenticated;
grant execute on function public.create_company(text, text) to authenticated;

create or replace function public.set_updated_at()
returns trigger language plpgsql
set search_path = ''
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

create trigger profiles_set_updated_at before update on public.profiles
for each row execute function public.set_updated_at();
create trigger companies_set_updated_at before update on public.companies
for each row execute function public.set_updated_at();
create trigger conversations_set_updated_at before update on public.conversations
for each row execute function public.set_updated_at();

alter table public.profiles enable row level security;
alter table public.companies enable row level security;
alter table public.company_members enable row level security;
alter table public.departments enable row level security;
alter table public.company_invites enable row level security;
alter table public.conversations enable row level security;
alter table public.conversation_members enable row level security;
alter table public.messages enable row level security;
alter table public.message_reads enable row level security;
alter table public.message_reactions enable row level security;

create policy "profiles_select_authenticated" on public.profiles
for select to authenticated using (
  id = (select auth.uid())
  or exists (
    select 1 from public.company_members mine
    join public.company_members theirs on theirs.company_id = mine.company_id
    where mine.user_id = (select auth.uid()) and mine.status = 'active'
      and theirs.user_id = profiles.id and theirs.status = 'active'
  )
);
create policy "profiles_insert_self" on public.profiles
for insert to authenticated with check (id = (select auth.uid()));
create policy "profiles_update_self" on public.profiles
for update to authenticated using (id = (select auth.uid()))
with check (id = (select auth.uid()));

create policy "companies_select_members" on public.companies
for select to authenticated using (public.is_active_company_member(id));
create policy "companies_update_admins" on public.companies
for update to authenticated using (public.has_company_role(id, array['owner','admin']::public.company_role[]))
with check (public.has_company_role(id, array['owner','admin']::public.company_role[]));

create policy "members_select_company" on public.company_members
for select to authenticated using (public.is_active_company_member(company_id));
create policy "members_update_admins" on public.company_members
for update to authenticated using (public.has_company_role(company_id, array['owner','admin']::public.company_role[]))
with check (public.has_company_role(company_id, array['owner','admin']::public.company_role[]));

create policy "departments_select_members" on public.departments
for select to authenticated using (public.is_active_company_member(company_id));
create policy "departments_manage_admins" on public.departments
for all to authenticated
using (public.has_company_role(company_id, array['owner','admin']::public.company_role[]))
with check (public.has_company_role(company_id, array['owner','admin']::public.company_role[]));

create policy "invites_select_admins" on public.company_invites
for select to authenticated using (public.has_company_role(company_id, array['owner','admin']::public.company_role[]));
create policy "invites_insert_admins" on public.company_invites
for insert to authenticated with check (
  invited_by = (select auth.uid())
  and public.has_company_role(company_id, array['owner','admin']::public.company_role[])
);
create policy "invites_update_admins" on public.company_invites
for update to authenticated using (public.has_company_role(company_id, array['owner','admin']::public.company_role[]))
with check (public.has_company_role(company_id, array['owner','admin']::public.company_role[]));

create policy "conversations_select_participants" on public.conversations
for select to authenticated using (public.is_conversation_member(id));
create policy "conversations_insert_company_members" on public.conversations
for insert to authenticated with check (
  created_by = (select auth.uid()) and public.is_active_company_member(company_id)
);
create policy "conversations_update_admins_or_creator" on public.conversations
for update to authenticated using (
  created_by = (select auth.uid())
  or public.has_company_role(company_id, array['owner','admin']::public.company_role[])
)
with check (public.is_active_company_member(company_id));

create policy "conversation_members_select_participants" on public.conversation_members
for select to authenticated using (public.is_conversation_member(conversation_id));
create policy "conversation_members_insert_admin_or_self" on public.conversation_members
for insert to authenticated with check (
  user_id = (select auth.uid()) and public.is_active_company_member(company_id)
  or public.has_company_role(company_id, array['owner','admin']::public.company_role[])
);
create policy "conversation_members_delete_admin_or_self" on public.conversation_members
for delete to authenticated using (
  user_id = (select auth.uid())
  or public.has_company_role(company_id, array['owner','admin']::public.company_role[])
);

create policy "messages_select_conversation_members" on public.messages
for select to authenticated using (public.is_conversation_member(conversation_id));
create policy "messages_insert_sender" on public.messages
for insert to authenticated with check (
  sender_id = (select auth.uid()) and public.is_conversation_member(conversation_id)
);
create policy "messages_update_sender_or_admin" on public.messages
for update to authenticated using (
  sender_id = (select auth.uid())
  or public.has_company_role(company_id, array['owner','admin']::public.company_role[])
)
with check (public.is_conversation_member(conversation_id));
create policy "messages_delete_sender_or_admin" on public.messages
for delete to authenticated using (
  sender_id = (select auth.uid())
  or public.has_company_role(company_id, array['owner','admin']::public.company_role[])
);

create policy "reads_select_conversation_members" on public.message_reads
for select to authenticated using (
  exists (select 1 from public.messages m
    where m.id = message_id and public.is_conversation_member(m.conversation_id))
);
create policy "reads_insert_self" on public.message_reads
for insert to authenticated with check (
  user_id = (select auth.uid())
  and exists (select 1 from public.messages m
    where m.id = message_id and public.is_conversation_member(m.conversation_id))
);
create policy "reads_update_self" on public.message_reads
for update to authenticated using (user_id = (select auth.uid()))
with check (user_id = (select auth.uid()));

create policy "reactions_select_conversation_members" on public.message_reactions
for select to authenticated using (
  exists (select 1 from public.messages m
    where m.id = message_id and public.is_conversation_member(m.conversation_id))
);
create policy "reactions_insert_self" on public.message_reactions
for insert to authenticated with check (
  user_id = (select auth.uid())
  and exists (select 1 from public.messages m
    where m.id = message_id and public.is_conversation_member(m.conversation_id))
);
create policy "reactions_delete_self" on public.message_reactions
for delete to authenticated using (user_id = (select auth.uid()));

-- Private company file storage. Object path must start with the company UUID.
insert into storage.buckets (id, name, public)
values ('company-files', 'company-files', false)
on conflict (id) do nothing;

create policy "company_files_select_members" on storage.objects
for select to authenticated using (
  bucket_id = 'company-files'
  and public.is_active_company_member(((storage.foldername(name))[1])::uuid)
);
create policy "company_files_insert_members" on storage.objects
for insert to authenticated with check (
  bucket_id = 'company-files'
  and public.is_active_company_member(((storage.foldername(name))[1])::uuid)
);
create policy "company_files_delete_admins" on storage.objects
for delete to authenticated using (
  bucket_id = 'company-files'
  and public.has_company_role(((storage.foldername(name))[1])::uuid, array['owner','admin']::public.company_role[])
);

commit;
