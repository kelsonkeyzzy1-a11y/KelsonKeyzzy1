begin;

revoke insert on public.fei_company_invites from authenticated;
grant select on public.fei_company_invites to authenticated;

drop policy if exists fei_storage_select on storage.objects;
drop policy if exists fei_storage_insert on storage.objects;
drop policy if exists fei_storage_delete on storage.objects;

create policy fei_storage_select on storage.objects for select to authenticated
using (
  bucket_id='fei-company-files'
  and split_part(name,'/',1) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
  and split_part(name,'/',2) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
  and public.fei_is_active_member(split_part(name,'/',1)::uuid)
  and public.fei_is_conversation_member(split_part(name,'/',2)::uuid)
);

create policy fei_storage_insert on storage.objects for insert to authenticated
with check (
  bucket_id='fei-company-files'
  and split_part(name,'/',1) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
  and split_part(name,'/',2) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
  and public.fei_is_active_member(split_part(name,'/',1)::uuid)
  and public.fei_is_conversation_member(split_part(name,'/',2)::uuid)
);

create policy fei_storage_delete on storage.objects for delete to authenticated
using (
  bucket_id='fei-company-files'
  and split_part(name,'/',1) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
  and public.fei_has_company_role(split_part(name,'/',1)::uuid,array['owner','admin'])
);

do $$
begin
  if exists(select 1 from pg_publication where pubname='supabase_realtime') then
    if not exists(select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='fei_messages') then
      alter publication supabase_realtime add table public.fei_messages;
    end if;
  end if;
end;
$$;

commit;