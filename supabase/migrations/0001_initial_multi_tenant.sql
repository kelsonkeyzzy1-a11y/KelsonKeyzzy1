-- FEI Actions Company: hardened multi-tenant foundation.
-- Uses fei_* names to coexist with the legacy public schema.
-- Apply only after a database backup and review in a staging project.
begin;

create extension if not exists pgcrypto;

create table public.fei_profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text not null default '',
  avatar_url text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create or replace function public.fei_handle_new_user()
returns trigger language plpgsql security definer
set search_path = ''
as $$
begin
  insert into public.fei_profiles(id,display_name)
  values(new.id,coalesce(new.raw_user_meta_data->>'full_name',''))
  on conflict(id) do update set display_name=excluded.display_name;
  return new;
end;
$$;

insert into public.fei_profiles(id,display_name)
select id,coalesce(raw_user_meta_data->>'full_name','') from auth.users
on conflict(id) do nothing;

drop trigger if exists fei_auth_user_created on auth.users;
create trigger fei_auth_user_created after insert on auth.users
for each row execute function public.fei_handle_new_user();

create table public.fei_companies (
  id uuid primary key default gen_random_uuid(),
  name text not null check (length(trim(name)) between 2 and 120),
  slug text not null unique check (slug ~ '^[a-z0-9][a-z0-9-]{1,62}$'),
  created_by uuid not null references auth.users(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.fei_company_members (
  company_id uuid not null references public.fei_companies(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  role text not null default 'member' check (role in ('owner','admin','manager','member')),
  status text not null default 'active' check (status in ('invited','active','suspended')),
  created_at timestamptz not null default now(),
  primary key (company_id,user_id)
);

alter table public.fei_company_members
  add constraint fei_company_members_profile_fk
  foreign key(user_id) references public.fei_profiles(id) on delete cascade;

create table public.fei_departments (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.fei_companies(id) on delete cascade,
  name text not null check (length(trim(name)) between 1 and 100),
  created_at timestamptz not null default now(),
  unique(company_id,name),
  unique(company_id,id)
);

create table public.fei_conversations (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.fei_companies(id) on delete cascade,
  type text not null check (type in ('direct','group')),
  title text,
  created_by uuid not null references auth.users(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique(company_id,id),
  check (type <> 'group' or (title is not null and length(trim(title)) between 1 and 120))
);

create table public.fei_conversation_members (
  company_id uuid not null,
  conversation_id uuid not null,
  user_id uuid not null,
  joined_at timestamptz not null default now(),
  last_read_at timestamptz,
  primary key(conversation_id,user_id),
  foreign key(company_id,conversation_id)
    references public.fei_conversations(company_id,id) on delete cascade,
  foreign key(company_id,user_id)
    references public.fei_company_members(company_id,user_id) on delete cascade
);

create table public.fei_messages (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null,
  conversation_id uuid not null,
  sender_id uuid not null,
  body text not null check (length(trim(body)) between 1 and 20000),
  reply_to_id uuid,
  edited_at timestamptz,
  deleted_at timestamptz,
  created_at timestamptz not null default now(),
  foreign key(company_id,conversation_id)
    references public.fei_conversations(company_id,id) on delete cascade,
  foreign key(conversation_id,sender_id)
    references public.fei_conversation_members(conversation_id,user_id) on delete cascade,
  unique(id,company_id,conversation_id),
  foreign key(reply_to_id,company_id,conversation_id)
    references public.fei_messages(id,company_id,conversation_id)
    on delete set null (reply_to_id)
);

create table public.fei_message_reads (
  message_id uuid not null references public.fei_messages(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  read_at timestamptz not null default now(),
  primary key(message_id,user_id)
);

create table public.fei_message_reactions (
  message_id uuid not null references public.fei_messages(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  reaction text not null check (reaction in ('👍','❤️','😂','😮','😢','🙏')),
  created_at timestamptz not null default now(),
  primary key(message_id,user_id,reaction)
);

create table public.fei_company_invites (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.fei_companies(id) on delete cascade,
  email text not null,
  role text not null default 'member' check (role in ('admin','manager','member')),
  token_hash text not null unique,
  invited_by uuid not null references auth.users(id),
  expires_at timestamptz not null,
  accepted_at timestamptz,
  created_at timestamptz not null default now()
);

create index fei_members_user_idx on public.fei_company_members(user_id,status);
create index fei_conversations_company_idx on public.fei_conversations(company_id,updated_at desc);
create index fei_conversation_members_user_idx on public.fei_conversation_members(user_id,conversation_id);
create index fei_messages_conversation_idx on public.fei_messages(conversation_id,created_at desc);
create index fei_invites_email_idx on public.fei_company_invites(lower(email));

create or replace function public.fei_is_active_member(p_company_id uuid)
returns boolean language sql stable security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.fei_company_members m
    where m.company_id=p_company_id and m.user_id=(select auth.uid()) and m.status='active'
  );
$$;

create or replace function public.fei_has_company_role(p_company_id uuid,p_roles text[])
returns boolean language sql stable security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.fei_company_members m
    where m.company_id=p_company_id and m.user_id=(select auth.uid())
      and m.status='active' and m.role=any(p_roles)
  );
$$;

create or replace function public.fei_is_conversation_member(p_conversation_id uuid)
returns boolean language sql stable security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.fei_conversation_members cm
    join public.fei_company_members m on m.company_id=cm.company_id and m.user_id=cm.user_id
    where cm.conversation_id=p_conversation_id and cm.user_id=(select auth.uid()) and m.status='active'
  );
$$;

create or replace function public.fei_create_company(p_name text,p_slug text)
returns uuid language plpgsql security definer
set search_path = ''
as $$
declare v_id uuid; v_user uuid := auth.uid();
begin
  if v_user is null then raise exception 'Authentication required'; end if;
  if length(trim(coalesce(p_name,''))) not between 2 and 120 then raise exception 'Invalid company name'; end if;
  if coalesce(p_slug,'') !~ '^[a-z0-9][a-z0-9-]{1,62}$' then raise exception 'Invalid company slug'; end if;
  insert into public.fei_companies(name,slug,created_by)
    values(trim(p_name),p_slug,v_user) returning id into v_id;
  insert into public.fei_company_members(company_id,user_id,role,status)
    values(v_id,v_user,'owner','active');
  return v_id;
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
  if not public.fei_is_active_member(p_company_id) then raise exception 'Active company membership required'; end if;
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

create or replace function public.fei_create_invite(
  p_company_id uuid,p_email text,p_role text default 'member'
)
returns text language plpgsql security definer
set search_path = ''
as $$
declare
  v_actor_role text;
  v_token text := encode(gen_random_bytes(32),'hex');
begin
  select role into v_actor_role from public.fei_company_members
   where company_id=p_company_id and user_id=auth.uid() and status='active';
  if v_actor_role is null or v_actor_role not in ('owner','admin') then raise exception 'Insufficient permissions'; end if;
  if p_role not in ('admin','manager','member') then raise exception 'Invalid invite role'; end if;
  if v_actor_role='admin' and p_role='admin' then raise exception 'Only owner can invite admins'; end if;
  if coalesce(p_email,'') !~* '^[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}
  p_company_id uuid,p_user_id uuid,p_status text
)
returns void language plpgsql security definer
set search_path = ''
as $$
declare v_actor_role text; v_target_role text;
begin
  select role into v_actor_role from public.fei_company_members
   where company_id=p_company_id and user_id=auth.uid() and status='active';
  select role into v_target_role from public.fei_company_members
   where company_id=p_company_id and user_id=p_user_id;
  if v_actor_role is null or v_actor_role not in ('owner','admin') then raise exception 'Insufficient permissions'; end if;
  if p_status not in ('active','suspended') then raise exception 'Invalid status'; end if;
  if v_target_role='owner' and v_actor_role<>'owner' then raise exception 'Only owner can modify owner'; end if;
  if v_target_role='admin' and v_actor_role<>'owner' then raise exception 'Only owner can modify admin'; end if;
  if p_user_id=auth.uid() and v_actor_role='owner' and p_status='suspended' then raise exception 'Owner cannot suspend self'; end if;
  update public.fei_company_members set status=p_status where company_id=p_company_id and user_id=p_user_id;
  if not found then raise exception 'Member not found'; end if;
end;
$$;

create or replace function public.fei_set_member_role(
  p_company_id uuid,p_user_id uuid,p_role text
)
returns void language plpgsql security definer
set search_path = ''
as $$
declare v_actor_role text; v_target_role text;
begin
  select role into v_actor_role from public.fei_company_members
   where company_id=p_company_id and user_id=auth.uid() and status='active';
  select role into v_target_role from public.fei_company_members
   where company_id=p_company_id and user_id=p_user_id;
  if v_actor_role is null or v_actor_role not in ('owner','admin') then raise exception 'Insufficient permissions'; end if;
  if p_role not in ('admin','manager','member') then raise exception 'Invalid role'; end if;
  if v_target_role='owner' then raise exception 'Owner role is protected'; end if;
  if v_actor_role='admin' and (v_target_role='admin' or p_role='admin') then raise exception 'Only owner can assign admin'; end if;
  update public.fei_company_members set role=p_role where company_id=p_company_id and user_id=p_user_id;
  if not found then raise exception 'Member not found'; end if;
end;
$$;

create or replace function public.fei_touch_updated_at()
returns trigger language plpgsql set search_path=''
as $$ begin new.updated_at=now(); return new; end; $$;

create trigger fei_companies_touch before update on public.fei_companies
for each row execute function public.fei_touch_updated_at();
create trigger fei_conversations_touch before update on public.fei_conversations
for each row execute function public.fei_touch_updated_at();

alter table public.fei_profiles enable row level security;
alter table public.fei_companies enable row level security;
alter table public.fei_company_members enable row level security;
alter table public.fei_departments enable row level security;
alter table public.fei_conversations enable row level security;
alter table public.fei_conversation_members enable row level security;
alter table public.fei_messages enable row level security;
alter table public.fei_message_reads enable row level security;
alter table public.fei_message_reactions enable row level security;
alter table public.fei_company_invites enable row level security;

create policy fei_profiles_select on public.fei_profiles for select to authenticated
using (id=auth.uid() or exists (
  select 1 from public.fei_company_members a join public.fei_company_members b on b.company_id=a.company_id
  where a.user_id=auth.uid() and a.status='active' and b.user_id=fei_profiles.id and b.status='active'
));
create policy fei_profiles_insert on public.fei_profiles for insert to authenticated with check(id=auth.uid());
create policy fei_profiles_update on public.fei_profiles for update to authenticated using(id=auth.uid()) with check(id=auth.uid());

create policy fei_companies_select on public.fei_companies for select to authenticated
using(public.fei_is_active_member(id));
create policy fei_company_members_select on public.fei_company_members for select to authenticated
using(public.fei_is_active_member(company_id));
create policy fei_departments_select on public.fei_departments for select to authenticated
using(public.fei_is_active_member(company_id));
create policy fei_departments_admin_manage on public.fei_departments for all to authenticated
using(public.fei_has_company_role(company_id,array['owner','admin']))
with check(public.fei_has_company_role(company_id,array['owner','admin']));

create policy fei_conversations_select on public.fei_conversations for select to authenticated
using(public.fei_is_conversation_member(id));
create policy fei_conversation_members_select on public.fei_conversation_members for select to authenticated
using(public.fei_is_conversation_member(conversation_id));

create policy fei_messages_select on public.fei_messages for select to authenticated
using(public.fei_is_conversation_member(conversation_id));
create policy fei_messages_insert on public.fei_messages for insert to authenticated
with check(sender_id=auth.uid() and public.fei_is_conversation_member(conversation_id));
create policy fei_messages_update_own on public.fei_messages for update to authenticated
using(sender_id=auth.uid() and public.fei_is_conversation_member(conversation_id))
with check(sender_id=auth.uid() and public.fei_is_conversation_member(conversation_id));

create policy fei_reads_select on public.fei_message_reads for select to authenticated
using(exists(select 1 from public.fei_messages m where m.id=message_id and public.fei_is_conversation_member(m.conversation_id)));
create policy fei_reads_insert on public.fei_message_reads for insert to authenticated
with check(user_id=auth.uid() and exists(select 1 from public.fei_messages m where m.id=message_id and public.fei_is_conversation_member(m.conversation_id)));
create policy fei_reads_update on public.fei_message_reads for update to authenticated
using(user_id=auth.uid() and exists(select 1 from public.fei_messages m where m.id=message_id and public.fei_is_conversation_member(m.conversation_id)))
with check(user_id=auth.uid() and exists(select 1 from public.fei_messages m where m.id=message_id and public.fei_is_conversation_member(m.conversation_id)));

create policy fei_reactions_select on public.fei_message_reactions for select to authenticated
using(exists(select 1 from public.fei_messages m where m.id=message_id and public.fei_is_conversation_member(m.conversation_id)));
create policy fei_reactions_insert on public.fei_message_reactions for insert to authenticated
with check(user_id=auth.uid() and exists(select 1 from public.fei_messages m where m.id=message_id and public.fei_is_conversation_member(m.conversation_id)));
create policy fei_reactions_delete on public.fei_message_reactions for delete to authenticated
using(user_id=auth.uid() and exists(select 1 from public.fei_messages m where m.id=message_id and public.fei_is_conversation_member(m.conversation_id)));

create policy fei_invites_admin_select on public.fei_company_invites for select to authenticated
using(public.fei_has_company_role(company_id,array['owner','admin']));
create policy fei_invites_admin_insert on public.fei_company_invites for insert to authenticated
with check(invited_by=auth.uid() and public.fei_has_company_role(company_id,array['owner','admin']));

revoke all on function public.fei_handle_new_user() from public, anon;
revoke all on function public.fei_is_active_member(uuid) from public, anon;
revoke all on function public.fei_has_company_role(uuid,text[]) from public, anon;
revoke all on function public.fei_is_conversation_member(uuid) from public, anon;
revoke all on function public.fei_create_company(text,text) from public, anon;
revoke all on function public.fei_create_conversation(uuid,text,text,uuid[]) from public, anon;
revoke all on function public.fei_create_invite(uuid,text,text) from public, anon;
revoke all on function public.fei_accept_invite(text) from public, anon;
revoke all on function public.fei_set_member_status(uuid,uuid,text) from public, anon;
revoke all on function public.fei_set_member_role(uuid,uuid,text) from public, anon;
grant execute on function public.fei_is_active_member(uuid) to authenticated;
grant execute on function public.fei_has_company_role(uuid,text[]) to authenticated;
grant execute on function public.fei_is_conversation_member(uuid) to authenticated;
grant execute on function public.fei_create_company(text,text) to authenticated;
grant execute on function public.fei_create_conversation(uuid,text,text,uuid[]) to authenticated;
grant execute on function public.fei_create_invite(uuid,text,text) to authenticated;
grant execute on function public.fei_accept_invite(text) to authenticated;
grant execute on function public.fei_set_member_status(uuid,uuid,text) to authenticated;
grant execute on function public.fei_set_member_role(uuid,uuid,text) to authenticated;

grant select,insert,update on public.fei_profiles to authenticated;
grant select on public.fei_companies,public.fei_company_members,public.fei_departments,
  public.fei_conversations,public.fei_conversation_members to authenticated;
grant insert,update on public.fei_departments to authenticated;
grant select,insert,update on public.fei_messages to authenticated;
grant select,insert,update on public.fei_message_reads to authenticated;
grant select,insert,delete on public.fei_message_reactions to authenticated;
grant select,insert on public.fei_company_invites to authenticated;

insert into storage.buckets(id,name,public)
values('fei-company-files','fei-company-files',false)
on conflict(id) do nothing;

create policy fei_storage_select on storage.objects for select to authenticated
using(bucket_id='fei-company-files' and
  case when split_part(name,'/',1) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
  then public.fei_is_active_member(split_part(name,'/',1)::uuid) else false end);
create policy fei_storage_insert on storage.objects for insert to authenticated
with check(bucket_id='fei-company-files' and
  case when split_part(name,'/',1) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
  then public.fei_is_active_member(split_part(name,'/',1)::uuid) else false end);
create policy fei_storage_delete on storage.objects for delete to authenticated
using(bucket_id='fei-company-files' and
  case when split_part(name,'/',1) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
  then public.fei_has_company_role(split_part(name,'/',1)::uuid,array['owner','admin']) else false end);

commit;
 then raise exception 'Invalid email'; end if;
  insert into public.fei_company_invites(company_id,email,role,token_hash,invited_by,expires_at)
  values(p_company_id,lower(trim(p_email)),p_role,encode(digest(v_token,'sha256'),'hex'),auth.uid(),now()+interval '7 days');
  return v_token;
end;
$$;

create or replace function public.fei_accept_invite(p_token text)
returns uuid language plpgsql security definer
set search_path = ''
as $$
declare
  v_user uuid := auth.uid();
  v_email text := lower(coalesce(auth.jwt()->>'email',''));
  v_invite public.fei_company_invites%rowtype;
  v_status text;
begin
  if v_user is null then raise exception 'Authentication required'; end if;
  if length(coalesce(p_token,'')) < 32 then raise exception 'Invalid invitation'; end if;
  select * into v_invite from public.fei_company_invites
   where token_hash=encode(digest(p_token,'sha256'),'hex')
     and lower(email)=v_email and accepted_at is null and expires_at>now()
   for update;
  if not found then raise exception 'Invitation is invalid, expired, or belongs to another email'; end if;
  select status into v_status from public.fei_company_members
   where company_id=v_invite.company_id and user_id=v_user;
  if v_status='suspended' then raise exception 'Membership is suspended'; end if;
  insert into public.fei_company_members(company_id,user_id,role,status)
  values(v_invite.company_id,v_user,v_invite.role,'active')
  on conflict(company_id,user_id) do nothing;
  update public.fei_company_invites set accepted_at=now() where id=v_invite.id;
  return v_invite.company_id;
end;
$$;

create or replace function public.fei_set_member_status(
  p_company_id uuid,p_user_id uuid,p_status text
)
returns void language plpgsql security definer
set search_path = ''
as $$
declare v_actor_role text; v_target_role text;
begin
  select role into v_actor_role from public.fei_company_members
   where company_id=p_company_id and user_id=auth.uid() and status='active';
  select role into v_target_role from public.fei_company_members
   where company_id=p_company_id and user_id=p_user_id;
  if v_actor_role is null or v_actor_role not in ('owner','admin') then raise exception 'Insufficient permissions'; end if;
  if p_status not in ('active','suspended') then raise exception 'Invalid status'; end if;
  if v_target_role='owner' and v_actor_role<>'owner' then raise exception 'Only owner can modify owner'; end if;
  if v_target_role='admin' and v_actor_role<>'owner' then raise exception 'Only owner can modify admin'; end if;
  if p_user_id=auth.uid() and v_actor_role='owner' and p_status='suspended' then raise exception 'Owner cannot suspend self'; end if;
  update public.fei_company_members set status=p_status where company_id=p_company_id and user_id=p_user_id;
  if not found then raise exception 'Member not found'; end if;
end;
$$;

create or replace function public.fei_set_member_role(
  p_company_id uuid,p_user_id uuid,p_role text
)
returns void language plpgsql security definer
set search_path = ''
as $$
declare v_actor_role text; v_target_role text;
begin
  select role into v_actor_role from public.fei_company_members
   where company_id=p_company_id and user_id=auth.uid() and status='active';
  select role into v_target_role from public.fei_company_members
   where company_id=p_company_id and user_id=p_user_id;
  if v_actor_role is null or v_actor_role not in ('owner','admin') then raise exception 'Insufficient permissions'; end if;
  if p_role not in ('admin','manager','member') then raise exception 'Invalid role'; end if;
  if v_target_role='owner' then raise exception 'Owner role is protected'; end if;
  if v_actor_role='admin' and (v_target_role='admin' or p_role='admin') then raise exception 'Only owner can assign admin'; end if;
  update public.fei_company_members set role=p_role where company_id=p_company_id and user_id=p_user_id;
  if not found then raise exception 'Member not found'; end if;
end;
$$;

create or replace function public.fei_touch_updated_at()
returns trigger language plpgsql set search_path=''
as $$ begin new.updated_at=now(); return new; end; $$;

create trigger fei_companies_touch before update on public.fei_companies
for each row execute function public.fei_touch_updated_at();
create trigger fei_conversations_touch before update on public.fei_conversations
for each row execute function public.fei_touch_updated_at();

alter table public.fei_profiles enable row level security;
alter table public.fei_companies enable row level security;
alter table public.fei_company_members enable row level security;
alter table public.fei_departments enable row level security;
alter table public.fei_conversations enable row level security;
alter table public.fei_conversation_members enable row level security;
alter table public.fei_messages enable row level security;
alter table public.fei_message_reads enable row level security;
alter table public.fei_message_reactions enable row level security;
alter table public.fei_company_invites enable row level security;

create policy fei_profiles_select on public.fei_profiles for select to authenticated
using (id=auth.uid() or exists (
  select 1 from public.fei_company_members a join public.fei_company_members b on b.company_id=a.company_id
  where a.user_id=auth.uid() and a.status='active' and b.user_id=fei_profiles.id and b.status='active'
));
create policy fei_profiles_insert on public.fei_profiles for insert to authenticated with check(id=auth.uid());
create policy fei_profiles_update on public.fei_profiles for update to authenticated using(id=auth.uid()) with check(id=auth.uid());

create policy fei_companies_select on public.fei_companies for select to authenticated
using(public.fei_is_active_member(id));
create policy fei_company_members_select on public.fei_company_members for select to authenticated
using(public.fei_is_active_member(company_id));
create policy fei_departments_select on public.fei_departments for select to authenticated
using(public.fei_is_active_member(company_id));
create policy fei_departments_admin_manage on public.fei_departments for all to authenticated
using(public.fei_has_company_role(company_id,array['owner','admin']))
with check(public.fei_has_company_role(company_id,array['owner','admin']));

create policy fei_conversations_select on public.fei_conversations for select to authenticated
using(public.fei_is_conversation_member(id));
create policy fei_conversation_members_select on public.fei_conversation_members for select to authenticated
using(public.fei_is_conversation_member(conversation_id));

create policy fei_messages_select on public.fei_messages for select to authenticated
using(public.fei_is_conversation_member(conversation_id));
create policy fei_messages_insert on public.fei_messages for insert to authenticated
with check(sender_id=auth.uid() and public.fei_is_conversation_member(conversation_id));
create policy fei_messages_update_own on public.fei_messages for update to authenticated
using(sender_id=auth.uid() and public.fei_is_conversation_member(conversation_id))
with check(sender_id=auth.uid() and public.fei_is_conversation_member(conversation_id));

create policy fei_reads_select on public.fei_message_reads for select to authenticated
using(exists(select 1 from public.fei_messages m where m.id=message_id and public.fei_is_conversation_member(m.conversation_id)));
create policy fei_reads_insert on public.fei_message_reads for insert to authenticated
with check(user_id=auth.uid() and exists(select 1 from public.fei_messages m where m.id=message_id and public.fei_is_conversation_member(m.conversation_id)));
create policy fei_reads_update on public.fei_message_reads for update to authenticated
using(user_id=auth.uid() and exists(select 1 from public.fei_messages m where m.id=message_id and public.fei_is_conversation_member(m.conversation_id)))
with check(user_id=auth.uid() and exists(select 1 from public.fei_messages m where m.id=message_id and public.fei_is_conversation_member(m.conversation_id)));

create policy fei_reactions_select on public.fei_message_reactions for select to authenticated
using(exists(select 1 from public.fei_messages m where m.id=message_id and public.fei_is_conversation_member(m.conversation_id)));
create policy fei_reactions_insert on public.fei_message_reactions for insert to authenticated
with check(user_id=auth.uid() and exists(select 1 from public.fei_messages m where m.id=message_id and public.fei_is_conversation_member(m.conversation_id)));
create policy fei_reactions_delete on public.fei_message_reactions for delete to authenticated
using(user_id=auth.uid() and exists(select 1 from public.fei_messages m where m.id=message_id and public.fei_is_conversation_member(m.conversation_id)));

create policy fei_invites_admin_select on public.fei_company_invites for select to authenticated
using(public.fei_has_company_role(company_id,array['owner','admin']));
create policy fei_invites_admin_insert on public.fei_company_invites for insert to authenticated
with check(invited_by=auth.uid() and public.fei_has_company_role(company_id,array['owner','admin']));

revoke all on function public.fei_handle_new_user() from public, anon;
revoke all on function public.fei_is_active_member(uuid) from public, anon;
revoke all on function public.fei_has_company_role(uuid,text[]) from public, anon;
revoke all on function public.fei_is_conversation_member(uuid) from public, anon;
revoke all on function public.fei_create_company(text,text) from public, anon;
revoke all on function public.fei_create_conversation(uuid,text,text,uuid[]) from public, anon;
revoke all on function public.fei_set_member_status(uuid,uuid,text) from public, anon;
revoke all on function public.fei_set_member_role(uuid,uuid,text) from public, anon;
grant execute on function public.fei_is_active_member(uuid) to authenticated;
grant execute on function public.fei_has_company_role(uuid,text[]) to authenticated;
grant execute on function public.fei_is_conversation_member(uuid) to authenticated;
grant execute on function public.fei_create_company(text,text) to authenticated;
grant execute on function public.fei_create_conversation(uuid,text,text,uuid[]) to authenticated;
grant execute on function public.fei_set_member_status(uuid,uuid,text) to authenticated;
grant execute on function public.fei_set_member_role(uuid,uuid,text) to authenticated;

grant select,insert,update on public.fei_profiles to authenticated;
grant select on public.fei_companies,public.fei_company_members,public.fei_departments,
  public.fei_conversations,public.fei_conversation_members to authenticated;
grant insert,update on public.fei_departments to authenticated;
grant select,insert,update on public.fei_messages to authenticated;
grant select,insert,update on public.fei_message_reads to authenticated;
grant select,insert,delete on public.fei_message_reactions to authenticated;
grant select,insert on public.fei_company_invites to authenticated;

insert into storage.buckets(id,name,public)
values('fei-company-files','fei-company-files',false)
on conflict(id) do nothing;

create policy fei_storage_select on storage.objects for select to authenticated
using(bucket_id='fei-company-files' and
  case when split_part(name,'/',1) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
  then public.fei_is_active_member(split_part(name,'/',1)::uuid) else false end);
create policy fei_storage_insert on storage.objects for insert to authenticated
with check(bucket_id='fei-company-files' and
  case when split_part(name,'/',1) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
  then public.fei_is_active_member(split_part(name,'/',1)::uuid) else false end);
create policy fei_storage_delete on storage.objects for delete to authenticated
using(bucket_id='fei-company-files' and
  case when split_part(name,'/',1) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
  then public.fei_has_company_role(split_part(name,'/',1)::uuid,array['owner','admin']) else false end);

commit;
