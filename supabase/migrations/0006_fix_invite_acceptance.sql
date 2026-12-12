begin;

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
  on conflict(company_id,user_id) do update
    set status='active'
    where public.fei_company_members.status='invited';
  update public.fei_company_invites set accepted_at=now() where id=v_invite.id;
  return v_invite.company_id;
end;
$$;

revoke all on function public.fei_accept_invite(text) from public, anon;
grant execute on function public.fei_accept_invite(text) to authenticated;

commit;