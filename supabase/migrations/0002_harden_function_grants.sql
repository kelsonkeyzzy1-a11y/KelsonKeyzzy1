begin;
revoke all on function public.fei_handle_new_user() from public, anon, authenticated;
revoke all on function public.fei_touch_updated_at() from public, anon, authenticated;
revoke all on function public.fei_create_invite(uuid,text,text) from public, anon;
revoke all on function public.fei_accept_invite(text) from public, anon;
grant execute on function public.fei_create_invite(uuid,text,text) to authenticated;
grant execute on function public.fei_accept_invite(text) to authenticated;
commit;