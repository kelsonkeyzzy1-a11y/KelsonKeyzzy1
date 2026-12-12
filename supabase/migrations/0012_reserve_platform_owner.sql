-- Reserve the FEI Actions platform owner account.
-- Ownership is granted only to the verified Supabase Auth identity.
begin;

create schema if not exists private;

create or replace function private.fei_is_platform_owner()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from auth.users u
    where u.id = (select auth.uid())
      and lower(btrim(coalesce(u.email, ''))) = 'kelsonkeyzzy1@gmail.com'
      and u.email_confirmed_at is not null
  );
$$;

revoke all on function private.fei_is_platform_owner() from public, anon, authenticated;

create or replace function public.fei_is_platform_owner()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce((select auth.uid()) is not null, false)
     and private.fei_is_platform_owner();
$$;

revoke all on function public.fei_is_platform_owner() from public, anon;
grant execute on function public.fei_is_platform_owner() to authenticated;

create or replace function public.fei_create_company(p_name text, p_slug text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_id uuid;
  v_user uuid := auth.uid();
begin
  if v_user is null then
    raise exception 'Authentication required';
  end if;

  if not private.fei_is_platform_owner() then
    raise exception 'Only the verified platform owner can create the first FEI Actions workspace. Use an invitation from the owner.';
  end if;

  if length(trim(coalesce(p_name, ''))) not between 2 and 120 then
    raise exception 'Invalid company name';
  end if;

  if coalesce(p_slug, '') !~ '^[a-z0-9][a-z0-9-]{1,62}$' then
    raise exception 'Invalid company slug';
  end if;

  insert into public.fei_companies(name, slug, created_by)
    values (trim(p_name), p_slug, v_user)
    returning id into v_id;

  insert into public.fei_company_members(company_id, user_id, role, status)
    values (v_id, v_user, 'owner', 'active');

  return v_id;
end;
$$;

revoke all on function public.fei_create_company(text, text) from public, anon;
grant execute on function public.fei_create_company(text, text) to authenticated;

commit;
