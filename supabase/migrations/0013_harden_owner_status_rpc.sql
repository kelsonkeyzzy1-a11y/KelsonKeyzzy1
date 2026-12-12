-- Keep the owner-status RPC invoker-scoped; the private helper performs the verified lookup.
begin;

grant usage on schema private to authenticated;
grant execute on function private.fei_is_platform_owner() to authenticated;

create or replace function public.fei_is_platform_owner()
returns boolean
language sql
stable
set search_path = ''
as $$
  select coalesce((select auth.uid()) is not null, false)
     and private.fei_is_platform_owner();
$$;

revoke all on function public.fei_is_platform_owner() from public, anon;
grant execute on function public.fei_is_platform_owner() to authenticated;

commit;
