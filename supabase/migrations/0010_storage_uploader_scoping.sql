begin;

drop policy if exists fei_storage_insert on storage.objects;
drop policy if exists fei_storage_delete on storage.objects;

create policy fei_storage_insert on storage.objects for insert to authenticated
with check (
  bucket_id='fei-company-files'
  and split_part(name,'/',1) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
  and split_part(name,'/',2) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
  and split_part(name,'/',3)=(select auth.uid())::text
  and exists (
    select 1 from public.fei_conversations c
    where c.id=split_part(name,'/',2)::uuid
      and c.company_id=split_part(name,'/',1)::uuid
      and private.fei_is_conversation_member(c.id)
  )
);

create policy fei_storage_delete on storage.objects for delete to authenticated
using (
  bucket_id='fei-company-files'
  and split_part(name,'/',1) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
  and split_part(name,'/',2) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
  and exists (
    select 1 from public.fei_conversations c
    where c.id=split_part(name,'/',2)::uuid
      and c.company_id=split_part(name,'/',1)::uuid
      and (
        split_part(name,'/',3)=(select auth.uid())::text
        or private.fei_has_company_role(c.company_id,array['owner','admin'])
      )
  )
);

commit;