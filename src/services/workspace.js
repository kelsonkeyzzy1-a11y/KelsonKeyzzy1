import { supabase } from "../lib/supabase";

function requireClient() {
  if (!supabase) throw new Error("Supabase não está configurado. Falta VITE_SUPABASE_URL e VITE_SUPABASE_ANON_KEY.");
  return supabase;
}

export async function listCompanies() {
  const client = requireClient();
  const { data, error } = await client
    .from("fei_companies")
    .select("id,name,slug,created_at")
    .order("created_at", { ascending: true });
  if (error) throw error;
  return data ?? [];
}

export async function createCompany({ name, slug }) {
  const client = requireClient();
  const { data, error } = await client.rpc("fei_create_company", {
    p_name: name.trim(),
    p_slug: slug.trim().toLowerCase()
  });
  if (error) throw error;
  return data;
}

export async function listCompanyConversations(companyId) {
  const client = requireClient();
  const { data, error } = await client
    .from("fei_conversations")
    .select("id,company_id,type,title,created_by,created_at,updated_at,fei_conversation_members(user_id)")
    .eq("company_id", companyId)
    .order("updated_at", { ascending: false });
  if (error) throw error;
  return (data ?? []).map((conversation) => ({
    ...conversation,
    name: conversation.title || "Conversa privada",
    kind: conversation.type,
    members: conversation.fei_conversation_members?.length ?? 0,
    preview: "",
    time: new Date(conversation.updated_at).toLocaleDateString("pt-AO"),
    messages: []
  }));
}

export async function listConversationMessages(conversationId) {
  const client = requireClient();
  const { data, error } = await client
    .from("fei_messages")
    .select("id,conversation_id,sender_id,body,reply_to_id,edited_at,deleted_at,created_at")
    .eq("conversation_id", conversationId)
    .order("created_at", { ascending: true })
    .limit(200);
  if (error) throw error;
  return data ?? [];
}

export async function createConversation({ companyId, type, title, memberIds = [] }) {
  const client = requireClient();
  const { data, error } = await client.rpc("fei_create_conversation", {
    p_company_id: companyId,
    p_type: type,
    p_title: title ?? "",
    p_member_ids: memberIds
  });
  if (error) throw error;
  return data;
}

export async function sendCompanyMessage({ companyId, conversationId, body, replyToId = null }) {
  const client = requireClient();
  const { data: { user }, error: userError } = await client.auth.getUser();
  if (userError) throw userError;
  if (!user) throw new Error("Inicia sessão para enviar mensagens.");
  const { data, error } = await client
    .from("fei_messages")
    .insert({
      company_id: companyId,
      conversation_id: conversationId,
      sender_id: user.id,
      body: body.trim(),
      reply_to_id: replyToId
    })
    .select("id,conversation_id,sender_id,body,reply_to_id,created_at")
    .single();
  if (error) throw error;
  return data;
}

export async function listCompanyDepartments(companyId) {
  const client = requireClient();
  const { data, error } = await client
    .from("fei_departments")
    .select("id,name,created_at")
    .eq("company_id", companyId)
    .order("name");
  if (error) throw error;
  return data ?? [];
}

export async function createCompanyDepartment({ companyId, name }) {
  const client = requireClient();
  const { data, error } = await client
    .from("fei_departments")
    .insert({ company_id: companyId, name: name.trim() })
    .select("id,name,created_at")
    .single();
  if (error) throw error;
  return data;
}

export async function listCompanyMembers(companyId) {
  const client = requireClient();
  const { data, error } = await client
    .from("fei_company_members")
    .select("company_id,user_id,role,status,created_at,fei_profiles(display_name,avatar_url)")
    .eq("company_id", companyId)
    .order("created_at");
  if (error) throw error;
  return data ?? [];
}

export function subscribeToConversation(conversationId, onMessage) {
  const client = requireClient();
  return client
    .channel(`fei-conversation-${conversationId}`)
    .on("postgres_changes", {
      event: "INSERT",
      schema: "public",
      table: "fei_messages",
      filter: `conversation_id=eq.${conversationId}`
    }, (payload) => onMessage(payload.new))
    .subscribe();
}

export async function createCompanyInvite({ companyId, email, role = "member" }) {
  const client = requireClient();
  const { data, error } = await client.rpc("fei_create_invite", {
    p_company_id: companyId,
    p_email: email.trim().toLowerCase(),
    p_role: role
  });
  if (error) throw error;
  return data;
}

export async function acceptCompanyInvite(token) {
  const client = requireClient();
  const { data, error } = await client.rpc("fei_accept_invite", { p_token: token });
  if (error) throw error;
  return data;
}
