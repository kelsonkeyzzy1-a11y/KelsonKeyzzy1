begin;

create or replace function public.is_ap()
returns boolean language sql stable security definer
set search_path = ''
as $$
  select coalesce((select p.is_approver from public.profiles p where p.id=auth.uid()),false);
$$;

create or replace function public.is_ok()
returns boolean language sql stable security definer
set search_path = ''
as $$
  select coalesce((select p.approved or p.is_approver from public.profiles p where p.id=auth.uid()),false);
$$;

create or replace function public.can_see(c text)
returns boolean language sql stable security definer
set search_path = ''
as $$
  select public.is_ok() and (
    c='geral'
    or public.is_ap()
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
  if not public.is_ap() then raise exception 'negado'; end if;
  update public.profiles set approved=true where id=target;
end;
$$;

create or replace function public.reject(target uuid)
returns void language plpgsql security definer
set search_path = ''
as $$
begin
  if not public.is_ap() then raise exception 'negado'; end if;
  delete from auth.users
   where id=target
     and not exists(select 1 from public.profiles where id=target and is_approver);
end;
$$;

revoke all on function public.approve(uuid) from public, anon, authenticated;
revoke all on function public.reject(uuid) from public, anon, authenticated;

commit;