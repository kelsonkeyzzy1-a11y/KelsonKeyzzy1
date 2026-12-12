begin;

revoke all on table
  public.fei_profiles,
  public.fei_companies,
  public.fei_company_members,
  public.fei_departments,
  public.fei_conversations,
  public.fei_conversation_members,
  public.fei_messages,
  public.fei_message_reads,
  public.fei_message_reactions,
  public.fei_company_invites,
  public.fei_attachments
from anon, authenticated;

grant select,insert,update on public.fei_profiles to authenticated;
grant select on public.fei_companies,public.fei_company_members,
  public.fei_conversations,public.fei_conversation_members,
  public.fei_company_invites to authenticated;
grant select,insert,update,delete on public.fei_departments to authenticated;
grant select,insert on public.fei_messages to authenticated;
grant select,insert,update on public.fei_message_reads to authenticated;
grant select,insert,delete on public.fei_message_reactions to authenticated;
grant select,insert,delete on public.fei_attachments to authenticated;

commit;