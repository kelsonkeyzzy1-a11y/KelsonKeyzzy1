import React, { useEffect, useMemo, useRef, useState } from "react";
import { createRoot } from "react-dom/client";
import {
  Activity, Archive, ArrowDown, ArrowLeft, AtSign, Bell, Check, CheckCheck,
  ChevronDown, ChevronLeft, ChevronRight, CircleHelp, Command, Copy, Download,
  File, FileImage, FileText, Hash, Image, Info, LayoutGrid, LogOut, Menu,
  MessageCircle, MessageSquare, MoreHorizontal, Paperclip, Palette, Plus, Pencil,
  Search, Send, Settings, ShieldCheck, Smile, Sparkles, Users, Video,
  X, Building2, BriefcaseBusiness, LockKeyhole, UserRound, Moon, Sun,
  Camera, Paintbrush, Upload, Trash2, Pin, Mic, Phone, Star, CheckCircle2
} from "lucide-react";
import { isSupabaseConfigured, supabase } from "./lib/supabase";
import "./styles.css";
import {
  listCompanies, isPlatformOwner, createCompany as createRemoteCompany, listCompanyConversations,
  listConversationMessages, createConversation as createRemoteConversation,
  sendCompanyMessage, listCompanyDepartments, createCompanyDepartment,
  listCompanyMembers, createCompanyInvite, acceptCompanyInvite, subscribeToConversation,
  uploadCompanyAttachment, editCompanyMessage, deleteCompanyMessage
} from "./services/workspace";

const seedChats = [];
const people = [];
const assistants = [
{id:"marta",name:"Marta Silva",role:"Gestão e administração",dept:"Administração",color:"#d985a6",description:"Organiza operações, prioridades, equipas e relatórios."},
{id:"paulo",name:"Paulo André",role:"Coordenação operacional",dept:"Operações",color:"#69b99c",description:"Ajuda a planear tarefas, prazos e processos."},
{id:"ines",name:"Inês Costa",role:"Design e produto",dept:"Produto",color:"#8b83e8",description:"Explora ideias, UX, interfaces e identidade visual."},
{id:"ana",name:"Ana Mateus",role:"Finanças e orçamento",dept:"Financeiro",color:"#d49a67",description:"Apoia orçamentos, despesas, receitas e controlo financeiro."},
{id:"david",name:"David Manuel",role:"Tecnologia e desenvolvimento",dept:"Tecnologia",color:"#6a9ed4",description:"Ajuda com programação, arquitectura e diagnóstico técnico."}
];
function assistantReply(agent,raw){
 const q=raw.toLowerCase();
 const rules={
 marta:[[/prioridade|urgente|organizar|plane|tarefa/,"Organiza assim: define o resultado, separa urgente de importante, atribui responsável, estabelece prazo e revê o progresso."],[/relat|indicador|kpi/,"Um relatório útil inclui objectivo, período, indicadores, resultados, desvios, causas e acções correctivas."]],
 paulo:[[/prazo|cronograma|tempo|agenda/,"Lista actividades, estima duração, identifica dependências e reserva margem para imprevistos. Cada tarefa precisa de responsável e critério de conclusão."],[/equipa|deleg|responsável|responsavel/,"Distribui o trabalho por competência e disponibilidade. Define responsável principal, colaboradores e ponto de controlo."]],
 ines:[[/cor|interface|design|visual|layout/,"Começa pela tarefa principal do utilizador. Prioriza hierarquia visual, contraste, consistência, espaçamento e adaptação a ecrãs pequenos."],[/produto|ideia|ux|utilizador|usuario/,"Valida o problema, quem o sente e como o resolve hoje. Cria um fluxo simples, testa com utilizadores e só depois amplia funcionalidades."]],
 ana:[[/orçamento|orcamento|despesa|custo|receita|saldo|finance/,"Organiza os dados em receitas, despesas fixas, despesas variáveis e saldo. Regista data, categoria, descrição, valor e comprovativo."],[/lucro|margem|preço|preco/,"Margem percentual = (preço de venda − custo total) ÷ preço de venda × 100. Inclui custos directos e indirectos."]],
 david:[[/erro|bug|falha|crash|não funciona|nao funciona/,"Reproduz o erro, recolhe a mensagem exacta, verifica logs, isola a alteração recente e testa uma hipótese de cada vez."],[/código|codigo|program|api|base de dados|database/,"Indica linguagem/framework, comportamento pretendido, restrições e código ou erro relevante. Nunca partilhes chaves secretas."]]};
 const hit=(rules[agent.id]||[]).find(([re])=>re.test(q));
 const fallback={marta:"Posso ajudar a organizar esta questão. Diz-me o objectivo, o prazo e o resultado esperado.",paulo:"Vamos transformar isso num plano operacional. Qual é a tarefa, responsável, prazo e critério de conclusão?",ines:"Vamos trabalhar a ideia. Quem vai utilizar o produto e que problema precisa de resolver?",ana:"Posso estruturar a análise financeira. Indica valores, período e moeda.",david:"Vamos analisar tecnicamente. Envia a mensagem de erro, tecnologia e o que já testaste."};
 return (hit?hit[1]:fallback[agent.id])+"\n\nSou um assistente local de apoio com conhecimento inicial. Confirma decisões críticas antes de as aplicar.";
}
const palettes = [
  {name:"Dourado clássico",accent:"#d8b45b",soft:"#f3dfaa"},
  {name:"Vermelho rubi",accent:"#d94a55",soft:"#ffb2b7"},
  {name:"Azul eléctrico",accent:"#5798e8",soft:"#b7d7ff"},
  {name:"Verde esmeralda",accent:"#45ae87",soft:"#a6ebce"},
  {name:"Violeta",accent:"#9b83e8",soft:"#d8caff"}
];

function readPrefs() {
  try { return JSON.parse(localStorage.getItem("fei-actions-prefs") || "{}"); }
  catch { return {}; }
}
function initials(name="") { return name.split(" ").map(x=>x[0]).slice(0,2).join("").toUpperCase(); }
function Avatar({name, color="#d8b45b", size="md", online=false}) {
  return <span className={`avatar avatar-${size}`} style={{"--avatar-color":color}}>{initials(name)}{online && <i className="online-dot"/>}</span>;
}
function App() {
  const prefs = readPrefs();
  const [chats,setChats] = useState([]);
  const [active,setActive] = useState("");
  const [tab,setTab] = useState("messages");
  const [activeAssistant,setActiveAssistant] = useState("marta");
  const [assistantDraft,setAssistantDraft] = useState("");
  const [assistantHistories,setAssistantHistories] = useState(()=>{try{return JSON.parse(localStorage.getItem("fei-actions-assistant-history")||"{}")}catch{return {}}});
  const [query,setQuery] = useState("");
  const [draft,setDraft] = useState("");
  const [showSettings,setShowSettings] = useState(false);
  const [showProfile,setShowProfile] = useState(false);
  const [showAuth,setShowAuth] = useState(false);
  const [showNew,setShowNew] = useState(false);
  const [showEmoji,setShowEmoji] = useState(false);
  const [showAttach,setShowAttach] = useState(false);
  const [mobileChat,setMobileChat] = useState(false);
  const [toast,setToast] = useState("");
  const [settingsTab,setSettingsTab] = useState("appearance");
  const [theme,setTheme] = useState(prefs.theme || "dark");
  const [accent,setAccent] = useState(prefs.accent || "#d8b45b");
  const [wallpaper,setWallpaper] = useState(prefs.wallpaper || "");
  const [wallpaperMode,setWallpaperMode] = useState(prefs.wallpaperMode || "aurora");
  const [glass,setGlass] = useState(prefs.glass ?? 0.82);
  const [user,setUser] = useState(null);
  const [platformOwner,setPlatformOwner] = useState(false);
  const [companies,setCompanies] = useState([]);
  const [activeCompanyId,setActiveCompanyId] = useState("");
  const [remoteMode,setRemoteMode] = useState(false);
  const [workspaceLoading,setWorkspaceLoading] = useState(false);
  const [workspaceError,setWorkspaceError] = useState("");
  const [showCompanySetup,setShowCompanySetup] = useState(false);
  const [companyName,setCompanyName] = useState("FEI Actions");
  const [companySlug,setCompanySlug] = useState("fei-actions");
  const [companyBusy,setCompanyBusy] = useState(false);
  const [companyMembers,setCompanyMembers] = useState([]);
  const [departments,setDepartments] = useState([]);
  const [newMemberIds,setNewMemberIds] = useState([]);
  const [showInvite,setShowInvite] = useState(false);
  const [inviteEmail,setInviteEmail] = useState("");
  const [inviteRole,setInviteRole] = useState("member");
  const [inviteToken,setInviteToken] = useState("");
  const [inviteBusy,setInviteBusy] = useState(false);
  const [inviteCode,setInviteCode] = useState(()=>new URLSearchParams(window.location.search).get("invite")||"");
  const [authMode,setAuthMode] = useState("signin");
  const [authEmail,setAuthEmail] = useState("Kelsonkeyzzy1@gmail.com");
  const [authPassword,setAuthPassword] = useState("");
  const [authName,setAuthName] = useState("");
  const [authBusy,setAuthBusy] = useState(false);
  const [authError,setAuthError] = useState("");
  const [newTitle,setNewTitle] = useState("");
  const [newType,setNewType] = useState("group");
  const [newDept,setNewDept] = useState("Geral");
  const [searchPeople,setSearchPeople] = useState("");
  const [replyTo,setReplyTo] = useState(null);
  const [isMobileMenu,setIsMobileMenu] = useState(false);
  const fileRef = useRef(null);
  const wallpaperRef = useRef(null);
  const bottomRef = useRef(null);
  const activeChat = chats.find(c=>c.id===active) || chats[0] || {id:"",name:"Sem conversas",kind:"group",members:0,dept:"",color:accent,online:0,messages:[],preview:"",time:""};
  const activeCompany = companies.find(c=>c.id===activeCompanyId);

  const refreshWorkspace = async (companyIdOverride="", userOverride=user) => {
    const currentUser=userOverride;
    if(!supabase || !currentUser) return;
    setWorkspaceLoading(true); setWorkspaceError("");
    try {
      const [companyRows, ownerAccess] = await Promise.all([listCompanies(), isPlatformOwner()]);
      setCompanies(companyRows);
      setPlatformOwner(ownerAccess);
      if(!companyRows.length) {
        setRemoteMode(true); setChats([]); setActive(""); setCompanyMembers([]); setDepartments([]);
        setShowCompanySetup(ownerAccess);
        if(!ownerAccess) setToast("Esta conta ainda não pertence a uma empresa. Solicita um código de convite ao proprietário e volta a iniciar sessão com esse código.");
        return;
      }
      const companyId = companyRows.some(c=>c.id===companyIdOverride) ? companyIdOverride :
        (companyRows.some(c=>c.id===activeCompanyId) ? activeCompanyId : companyRows[0].id);
      setActiveCompanyId(companyId);
      const [conversationRows,memberRows,departmentRows] = await Promise.all([
        listCompanyConversations(companyId), listCompanyMembers(companyId), listCompanyDepartments(companyId)
      ]);
      const mapped = await Promise.all(conversationRows.map(async c => {
        const rows = await listConversationMessages(c.id);
        return {
          ...c, color:accent, online:0, dept:"", unread:0, pinned:false,
          preview:rows.at(-1)?.body || "Sem mensagens ainda",
          time:new Date(c.updated_at).toLocaleDateString("pt-AO"),
          messages:rows.map(m=>({
            id:m.id, by:m.sender_id===currentUser.id?"Tu":(memberRows.find(x=>x.user_id===m.sender_id)?.fei_profiles?.display_name||"Membro"),
            initials:m.sender_id===currentUser.id?initials(currentUser.user_metadata?.full_name||currentUser.email||"Tu"):"M",
            text:m.deleted_at?"Mensagem eliminada":(m.attachment?"":m.body), attachment:m.attachment||null,
            time:new Date(m.created_at).toLocaleTimeString("pt-AO",{hour:"2-digit",minute:"2-digit"}),
            mine:m.sender_id===currentUser.id, read:false, reply:null, replyToId:m.reply_to_id
          }))
        };
      }));
      setCompanyMembers(memberRows.map(m=>({
        userId:m.user_id,name:m.fei_profiles?.display_name||"Membro",
        role:m.role,dept:"",initials:initials(m.fei_profiles?.display_name||"Membro"),
        color:accent,online:false,status:m.status
      })));
      setDepartments(departmentRows);
      setChats(mapped);
      setActive(mapped[0]?.id||"");
      setRemoteMode(true);
      setShowCompanySetup(false);
    } catch(err) {
      setWorkspaceError(err.message||"Falha ao carregar o workspace.");
      setChats([]); setActive("");
      setRemoteMode(false);
      setToast("Backend: "+(err.message||"não foi possível carregar os dados."));
    } finally { setWorkspaceLoading(false); }
  };

  const handleCreateCompany = async (e) => {
    e?.preventDefault();
    if(!companyName.trim() || !companySlug.trim()) return;
    setCompanyBusy(true);
    try {
      const id=await createRemoteCompany({name:companyName,slug:companySlug});
      await refreshWorkspace(id);
      setShowCompanySetup(false);
      notify("Empresa criada com segurança.");
    } catch(err) { setWorkspaceError(err.message||"Não foi possível criar a empresa."); }
    finally { setCompanyBusy(false); }
  };

  const handleCreateInvite = async (e) => {
    e?.preventDefault();
    if(!activeCompanyId || !inviteEmail.trim()) return;
    setInviteBusy(true);
    try {
      const token=await createCompanyInvite({companyId:activeCompanyId,email:inviteEmail,role:inviteRole});
      setInviteToken(token);
      notify("Convite criado. Partilha o código com a pessoa convidada.");
    } catch(err) { notify(err.message||"Não foi possível criar o convite."); }
    finally { setInviteBusy(false); }
  };

  const handleCreateDepartment = async () => {
    const name=window.prompt("Nome do novo departamento:");
    if(!name?.trim() || !activeCompanyId) return;
    try { await createCompanyDepartment({companyId:activeCompanyId,name}); setDepartments(await listCompanyDepartments(activeCompanyId)); notify("Departamento criado."); }
    catch(err) { notify(err.message||"Não foi possível criar o departamento."); }
  };

  useEffect(()=>{if(!user&&!remoteMode)localStorage.setItem("fei-actions-chats","[]");},[user,remoteMode]);
  useEffect(()=>{localStorage.setItem("fei-actions-assistant-history",JSON.stringify(assistantHistories));},[assistantHistories]);
  useEffect(()=>{ localStorage.setItem("fei-actions-prefs",JSON.stringify({theme,accent,wallpaper,wallpaperMode,glass})); },[theme,accent,wallpaper,wallpaperMode,glass]);
  useEffect(()=>{ if(!supabase) return; supabase.auth.getSession().then(({data})=>setUser(data.session?.user||null)); const {data:{subscription}}=supabase.auth.onAuthStateChange((_event,session)=>{setUser(session?.user||null);if(!session){setRemoteMode(false);setChats([]);setActive("");}}); return ()=>subscription.unsubscribe(); },[]);
  useEffect(()=>{ if(user&&supabase) refreshWorkspace("",user); else {setRemoteMode(false);setCompanies([]);setActiveCompanyId("");setChats([]);setActive("");} },[user]);
  useEffect(()=>{ if(!remoteMode || !activeChat.id) return; const channel=subscribeToConversation(activeChat.id,(row)=>{
    const msg={id:row.id,by:row.sender_id===user?.id?"Tu":"Membro",initials:row.sender_id===user?.id?"K":"M",text:row.body,time:new Date(row.created_at).toLocaleTimeString("pt-AO",{hour:"2-digit",minute:"2-digit"}),mine:row.sender_id===user?.id,read:false};
    setChats(prev=>prev.map(c=>c.id===activeChat.id && !c.messages.some(m=>m.id===row.id)?{...c,messages:[...c.messages,msg],preview:row.body,time:"Agora"}:c));
  }); return ()=>{ if(channel) supabase.removeChannel(channel); }; },[remoteMode,activeChat.id,user?.id]);
  useEffect(()=>{ bottomRef.current?.scrollIntoView({behavior:"smooth",block:"end"}); },[active,chats]);
  useEffect(()=>{ if(!toast) return; const t=setTimeout(()=>setToast(""),2800); return ()=>clearTimeout(t); },[toast]);

  const filteredChats = useMemo(()=>chats.filter(c=>c.name.toLowerCase().includes(query.toLowerCase()) || c.preview.toLowerCase().includes(query.toLowerCase())),[chats,query]);
  const visiblePeople = remoteMode ? companyMembers : [];
  const filteredPeople = visiblePeople.filter(p=>(p.name||"").toLowerCase().includes(searchPeople.toLowerCase()) || (p.dept||"").toLowerCase().includes(searchPeople.toLowerCase()));
  const notify = (s)=>setToast(s);
  const sendMessage = async (e) => {
    e?.preventDefault();
    const text = draft.trim();
    if(!text || !activeChat.id) return;
    if(remoteMode) {
      try {
        const saved=await sendCompanyMessage({companyId:activeCompanyId,conversationId:activeChat.id,body:text,replyToId:replyTo?.id||null});
        const msg={id:saved.id,by:"Tu",initials:initials(user?.user_metadata?.full_name||user?.email||"Tu"),text:saved.body,time:new Date(saved.created_at).toLocaleTimeString("pt-AO",{hour:"2-digit",minute:"2-digit"}),mine:true,read:false,reply:replyTo?.text};
        setChats(prev=>prev.map(c=>c.id===active?{...c,messages:[...c.messages,msg],preview:text,time:"Agora",unread:0}:c));
      } catch(err) { notify(err.message||"Falha ao enviar mensagem."); return; }
    } else {
      const msg = {id:Date.now(),by:user?.user_metadata?.full_name || "Kelson",initials:user?.user_metadata?.full_name ? initials(user.user_metadata.full_name) : "K",text,time:new Date().toLocaleTimeString("pt-AO",{hour:"2-digit",minute:"2-digit"}),mine:true,read:false,reply:replyTo?.text};
      setChats(prev=>prev.map(c=>c.id===active?{...c,messages:[...c.messages,msg],preview:text,time:"Agora",unread:0}:c));
    }
    setDraft(""); setReplyTo(null);
  };
  const openChat = (id) => { setActive(id); setTab("messages"); setMobileChat(true); setIsMobileMenu(false); setChats(prev=>prev.map(c=>c.id===id?{...c,unread:0}:c)); };
  const sendAssistantMessage = (e)=>{e?.preventDefault();const value=assistantDraft.trim();if(!value)return;const agent=assistants.find(a=>a.id===activeAssistant)||assistants[0];const now=Date.now(),time=new Date().toLocaleTimeString("pt-AO",{hour:"2-digit",minute:"2-digit"});const pair=[{id:now,by:"Tu",text:value,time,mine:true},{id:now+1,by:agent.name,text:assistantReply(agent,value),time,mine:false}];setAssistantHistories(prev=>({...prev,[agent.id]:[...(prev[agent.id]||[]),...pair]}));setAssistantDraft("");};

  const createChat = async () => {
    if(!newTitle.trim()) return;
    if(remoteMode) {
      if(!newMemberIds.length) { notify("Selecciona pelo menos um colega para participar."); return; }
      try {
        const id=await createRemoteConversation({companyId:activeCompanyId,type:newType,title:newTitle,memberIds:newMemberIds});
        await refreshWorkspace(activeCompanyId);
        setActive(id); setNewTitle(""); setNewMemberIds([]); setShowNew(false); setMobileChat(true);
        notify("Conversa criada e participantes adicionados.");
      } catch(err) { notify(err.message||"Não foi possível criar a conversa."); }
      return;
    }
    const id = "local-"+Date.now();
    setChats(prev=>[{id,name:newTitle.trim(),kind:newType,members:newType==="group"?3:2,dept:newDept,unread:0,online:0,color:accent,preview:"Conversa criada agora",time:"Agora",messages:[]} ,...prev]);
    setActive(id); setNewTitle(""); setShowNew(false); setMobileChat(true); notify("Conversa criada neste dispositivo.");
  };
  const handleAuth = async (e) => {
    e.preventDefault(); setAuthError("");
    if(!supabase){setAuthError("O Supabase não está configurado.");return;}
    setAuthBusy(true);
    try {
      const normalizedEmail=authEmail.trim().toLowerCase();
      const result = authMode==="signup"
        ? await supabase.auth.signUp({email:normalizedEmail,password:authPassword,options:{data:{full_name:authName.trim()}}})
        : await supabase.auth.signInWithPassword({email:normalizedEmail,password:authPassword});
      if(result.error) throw result.error;
      if(authMode==="signup" && !result.data.session) {
        setAuthError(normalizedEmail==="kelsonkeyzzy1@gmail.com" ? "Conta criada. Confirma o e-mail enviado para Kelsonkeyzzy1@gmail.com. Depois inicia sessão para activar os privilégios de proprietário." : "Conta criada. Confirma o e-mail e depois inicia sessão.");
      } else {
        if(inviteCode.trim()) { await acceptCompanyInvite(inviteCode.trim()); setInviteCode(""); }
        setUser(result.data.user);
        setShowAuth(false); notify("Sessão iniciada.");
        await refreshWorkspace("",result.data.user);
      }
    } catch(err){setAuthError(err.message || "Não foi possível autenticar.");}
    finally{setAuthBusy(false);}
  };
  const logout = async()=>{ if(supabase) await supabase.auth.signOut(); setChats([]);setActive("");setRemoteMode(false);setPlatformOwner(false);setUser(null);setShowProfile(false);notify("Sessão terminada."); };
  const setWallpaperFile = (file) => {
    if(!file) return;
    if(!file.type.startsWith("image/")){notify("Escolhe um ficheiro de imagem.");return;}
    if(file.size>10*1024*1024){notify("A imagem original deve ter menos de 10 MB.");return;}
    const reader=new FileReader();
    reader.onerror=()=>notify("Não foi possível ler a imagem.");
    reader.onload=()=>{
      const image=new window.Image();
      image.onerror=()=>notify("A imagem não pôde ser processada.");
      image.onload=()=>{
        const scale=Math.min(1,1600/Math.max(image.width,image.height));
        const width=Math.max(1,Math.round(image.width*scale));
        const height=Math.max(1,Math.round(image.height*scale));
        const canvas=document.createElement("canvas");
        canvas.width=width; canvas.height=height;
        const context=canvas.getContext("2d");
        if(!context){notify("Este dispositivo não conseguiu processar a imagem.");return;}
        context.drawImage(image,0,0,width,height);
        const compressed=canvas.toDataURL("image/jpeg",0.78);
        if(compressed.length>4_000_000){notify("A imagem continua demasiado pesada. Escolhe uma imagem mais pequena.");return;}
        setWallpaper(compressed);setWallpaperMode("custom");notify("Fundo personalizado aplicado.");
      };
      image.src=String(reader.result);
    };
    reader.readAsDataURL(file);
  };
  const clearWallpaper=()=>{setWallpaper("");setWallpaperMode("aurora");notify("Fundo original restaurado.");};
  const addAttachment=async(file)=>{
    if(!file)return;
    if(remoteMode) {
      try {
        const saved=await uploadCompanyAttachment({companyId:activeCompanyId,conversationId:activeChat.id,file});
        const msg={id:saved.id,by:"Tu",initials:initials(user?.user_metadata?.full_name||user?.email||"Tu"),text:"",time:new Date(saved.created_at).toLocaleTimeString("pt-AO",{hour:"2-digit",minute:"2-digit"}),mine:true,read:false,attachment:saved.attachment};
        setChats(prev=>prev.map(c=>c.id===activeChat.id?{...c,messages:[...c.messages,msg],preview:"📎 "+file.name,time:"Agora"}:c));
        notify("Anexo enviado para a conversa.");
      } catch(err) { notify(err.message||"Falha ao enviar o anexo."); }
    } else {
      const label=file.name;
      setChats(prev=>prev.map(c=>c.id===active?{...c,messages:[...c.messages,{id:Date.now(),by:"Kelson",initials:"K",text:"Anexo: "+label,time:"Agora",mine:true,attachment:{name:label,type:file.type,size:file.size}}],preview:"📎 "+label,time:"Agora"}:c));
      notify("Anexo adicionado à demonstração local.");
    }
    setShowAttach(false);
  };

  return <div className={`app-shell theme-${theme}`} style={{"--accent":accent,"--glass":glass,"--wallpaper":wallpaper? `url(${wallpaper})`:"none"}}>
    <div className={`ambient ambient-${wallpaperMode}`} />
    <aside className={`sidebar ${isMobileMenu?"sidebar-open":""} ${mobileChat?"sidebar-mobile-hidden":""}`}>
      <div className="brand-row">
        <div className="brand-mark">F<span>.</span></div>
        <div className="brand-copy"><b>FEI ACTIONS</b><small>COMPANY WORKSPACE</small></div>
        <button className="icon-btn sidebar-close" onClick={()=>setIsMobileMenu(false)} aria-label="Fechar menu"><X size={18}/></button>
      </div>
      <button className="company-switch" onClick={()=>{if(companies.length>1){const i=companies.findIndex(c=>c.id===activeCompanyId);refreshWorkspace(companies[(i+1)%companies.length].id);}else setShowCompanySetup(true);}}>
        <span className="company-emblem"><Building2 size={17}/></span>
        <span className="company-meta"><b>{activeCompany?.name||"FEI Actions"}</b><small>{companies.length>1?`${companies.length} empresas · tocar para alternar`:"Workspace empresarial"}</small></span>
        <ChevronDown size={16} className="muted-icon"/>
      </button>
      <button className="compose-btn" onClick={()=>setShowNew(true)}><Plus size={17}/> Nova conversa <span>⌘ K</span></button>
      <div className="nav-label">ESPAÇO DE TRABALHO</div>
      <nav className="main-nav">
        <button className={tab==="messages"?"active":""} onClick={()=>{setTab("messages");setMobileChat(false)}}><MessageSquare size={18}/> Mensagens</button>
        <button className={tab==="assistants"?"active":""} onClick={()=>{setTab("assistants");setMobileChat(false)}}><Sparkles size={18}/> Assistentes IA</button>
        <button className={tab==="people"?"active":""} onClick={()=>setTab("people")}><Users size={18}/> Pessoas</button>
        <button className={tab==="departments"?"active":""} onClick={()=>setTab("departments")}><LayoutGrid size={18}/> Departamentos</button>
        <button className={tab==="files"?"active":""} onClick={()=>setTab("files")}><Archive size={18}/> Ficheiros</button>
      </nav>
      <div className="section-head"><span>CONVERSAS</span><button onClick={()=>setShowNew(true)} aria-label="Adicionar conversa"><Plus size={15}/></button></div>
      <div className="chat-list">
        <button className="assistant-shortcut" onClick={()=>{setTab("assistants");setMobileChat(false)}}><Sparkles size={15}/><span><b>Assistentes IA</b><small>Fala com os teus especialistas</small></span><ChevronRight size={14}/></button>
        {filteredChats.map(c=><button key={c.id} className={`chat-item ${active===c.id&&tab==="messages"?"selected":""}`} onClick={()=>openChat(c.id)}>
          <span className="chat-avatar-wrap">{c.kind==="group"?<span className="group-avatar" style={{"--avatar-color":c.color}}><Users size={17}/></span>:<Avatar name={c.name} color={c.color} online={!!c.online}/>}</span>
          <span className="chat-info"><b>{c.name}{c.pinned&&<Pin size={10}/>}</b><small>{c.preview}</small></span>
          <span className="chat-meta"><small>{c.time}</small>{c.unread>0&&<i>{c.unread}</i>}</span>
        </button>)}
        {filteredChats.length===0&&<div className="empty-mini">Ainda não existem conversas humanas.</div>}
      </div>
      <div className="sidebar-bottom">
        <div className="workspace-status"><span className="status-dot"/><span><b>Workspace activo</b><small>{isSupabaseConfigured?"Ligação Supabase configurada":"Modo de pré-visualização"}</small></span><Activity size={15}/></div>
        <button className="profile-mini" onClick={()=>setShowProfile(true)}>
          <Avatar name={user?.user_metadata?.full_name||"Kelson"} color={accent}/>
          <span><b>{user?.user_metadata?.full_name||"Kelson"}</b><small>{user?.email||"Administrador local"}</small></span>
          <MoreHorizontal size={18}/>
        </button>
      </div>
    </aside>

    <main className="main-area">
      <header className="topbar">
        <div className="top-left"><button className="icon-btn mobile-menu-btn" onClick={()=>setIsMobileMenu(true)}><Menu size={19}/></button><span className="crumb">FEI Actions</span><ChevronRight size={14}/><b>{tab==="messages"?"Mensagens":tab==="assistants"?"Assistentes IA":tab==="people"?"Pessoas":tab==="departments"?"Departamentos":"Ficheiros"}</b></div>
        <div className="top-actions">
          <div className="global-search"><Search size={16}/><input value={query} onChange={e=>setQuery(e.target.value)} placeholder="Pesquisar..." /><kbd>⌘ K</kbd></div>
          <button className="icon-btn" aria-label="Notificações" onClick={()=>notify("Não tens notificações novas.")}><Bell size={18}/><i className="notification-dot"/></button>
          <span className="top-divider"/>
          <button className="top-avatar" onClick={()=>setShowProfile(true)}><Avatar name={user?.user_metadata?.full_name||"Kelson"} color={accent} size="sm"/></button>
        </div>
      </header>

      {tab==="messages"&&<div className={`messenger ${mobileChat?"chat-open":""}`}>
        <section className="conversation-panel">
          <div className="conversation-heading">
            <div className="conversation-title">
              <button className="icon-btn back-mobile" onClick={()=>setMobileChat(false)}><ArrowLeft size={18}/></button>
              {activeChat.kind==="group"?<span className="group-avatar large" style={{"--avatar-color":activeChat.color}}><Users size={20}/></span>:<Avatar name={activeChat.name} color={activeChat.color} online={!!activeChat.online} size="lg"/>}
              <div><h2>{activeChat.name}</h2><p>{activeChat.id?(activeChat.kind==="group"?`${activeChat.members} membros · ${activeChat.dept}`:activeChat.online?"Disponível agora":"Visto recentemente"):"Escolhe uma conversa para começar"}</p></div>
            </div>
            <div className="heading-actions"><button className="icon-btn" onClick={()=>notify("A pesquisa nesta conversa estará disponível com o backend.")}><Search size={18}/></button><button className="icon-btn" onClick={()=>notify("Chamada de voz será integrada numa fase posterior.")}><Phone size={18}/></button><button className="icon-btn" onClick={()=>notify("Detalhes da conversa") }><MoreHorizontal size={19}/></button></div>
          </div>
          <div className="message-scroll">
            {activeChat.id&&<div className="day-divider"><span>HOJE</span></div>}
            {!activeChat.id&&<div className="files-empty"><h3>As tuas conversas começam aqui</h3><p>Abre Assistentes IA para conversar com a equipa digital ou convida membros reais.</p><button className="primary-btn" onClick={()=>setTab("assistants")}><Sparkles size={15}/> Abrir assistentes</button></div>}
            {activeChat.messages.map((m,i)=><div key={m.id} className={`message-row ${m.mine?"mine":""}`}>
              {!m.mine&&<Avatar name={m.by} color={people.find(p=>p.name===m.by)?.color||"#7f8b9b"} size="sm"/>}
              <div className="message-stack">
                {!m.mine&&<div className="message-author">{m.by}</div>}
                <div className="message-bubble">
                  {m.reply&&<div className="quoted-message">{m.reply}</div>}
                  {m.attachment&&<div className="attachment-card"><span><FileText size={19}/></span><div><b>{m.attachment.name}</b><small>{(m.attachment.size/1024).toFixed(0)} KB · {remoteMode?"Armazenamento privado":"Anexo local"}</small></div>{m.attachment.url?<button onClick={()=>window.open(m.attachment.url,"_blank","noopener,noreferrer")} aria-label="Abrir anexo"><Download size={16}/></button>:<Download size={16}/>}</div>}
                  {m.text}
                </div>
                <div className="message-meta"><span>{m.time}</span>{m.mine&&<CheckCheck size={13} className={m.read?"read-check":""}/>}<button onClick={()=>setReplyTo(m)} title="Responder"><MessageCircle size={12}/></button>{remoteMode&&m.mine&&!m.attachment&&<button title="Editar mensagem" onClick={async()=>{const value=window.prompt("Editar mensagem:",m.text);if(value?.trim()&&value.trim()!==m.text){try{await editCompanyMessage(m.id,value);await refreshWorkspace(activeCompanyId);}catch(err){notify(err.message||"Não foi possível editar.");}}}}><Pencil size={12}/></button>}{remoteMode&&m.mine&&<button title="Eliminar mensagem" onClick={async()=>{if(window.confirm("Eliminar esta mensagem?")){try{await deleteCompanyMessage(m.id);await refreshWorkspace(activeCompanyId);}catch(err){notify(err.message||"Não foi possível eliminar.");}}}}><Trash2 size={12}/></button>}</div>
              </div>
            </div>)}
            <div ref={bottomRef}/>
          </div>
          {replyTo&&<div className="reply-preview"><div><small>A responder a {replyTo.by}</small><span>{replyTo.text}</span></div><button onClick={()=>setReplyTo(null)}><X size={16}/></button></div>}
          <form className="composer" onSubmit={sendMessage}>
            <div className="composer-tools">
              <button type="button" className="icon-btn" onClick={()=>setShowAttach(!showAttach)}><Paperclip size={18}/></button>
              <button type="button" className="icon-btn" onClick={()=>setShowEmoji(!showEmoji)}><Smile size={18}/></button>
              {showAttach&&<div className="attach-pop"><button type="button" onClick={()=>fileRef.current?.click()}><File size={16}/> Documento</button><button type="button" onClick={()=>fileRef.current?.click()}><Image size={16}/> Imagem ou vídeo</button><input ref={fileRef} type="file" hidden onChange={e=>addAttachment(e.target.files?.[0])}/></div>}
              {showEmoji&&<div className="emoji-pop">{["😀","🔥","❤️","👍","🎉","🙏","🚀","✨"].map(x=><button type="button" key={x} onClick={()=>{setDraft(d=>d+x);setShowEmoji(false)}}>{x}</button>)}</div>}
            </div>
            <input value={draft} onChange={e=>setDraft(e.target.value)} placeholder={`Escreve uma mensagem para ${activeChat.name}...`} aria-label="Mensagem"/>
            <button type="submit" className="send-btn" disabled={!draft.trim()||!activeChat.id}><Send size={17}/></button>
          </form>
          <div className="composer-hint"><LockKeyhole size={11}/> As conversas empresariais serão protegidas por permissões e RLS no servidor.</div>
        </section>
        <aside className="details-panel">
          <div className="details-top"><span>DETALHES</span><button className="icon-btn" onClick={()=>notify("Painel de detalhes") }><MoreHorizontal size={18}/></button></div>
          <div className="details-hero">{activeChat.kind==="group"?<span className="group-avatar hero-avatar" style={{"--avatar-color":activeChat.color}}><Users size={27}/></span>:<Avatar name={activeChat.name} color={activeChat.color} size="xl" online={!!activeChat.online}/>}<h3>{activeChat.name}</h3><p>{activeChat.kind==="group"?"Grupo de trabalho":activeChat.dept}</p><div className="detail-quick"><button onClick={()=>notify("Chamada ainda não activada.")}><Phone size={16}/></button><button onClick={()=>notify("Videochamada ainda não activada.")}><Video size={16}/></button><button onClick={()=>notify("Pesquisa em breve.")}><Search size={16}/></button></div></div>
          <div className="detail-section"><div className="detail-section-title">Sobre a conversa <ChevronDown size={14}/></div><p>{activeChat.kind==="group"?"Espaço de colaboração da equipa.":"Conversa privada da organização."}</p></div>
          <div className="detail-section"><div className="detail-section-title">Membros <span>{activeChat.members}</span></div>
            {(activeChat.kind==="group"?people.slice(0,3):people.filter(p=>p.name===activeChat.name).slice(0,1)).map(p=><div className="member-line" key={p.name}><Avatar name={p.name} color={p.color} size="xs" online={p.online}/><span>{p.name}<small>{p.role}</small></span><i className={p.online?"member-online":""}/></div>)}
            <button className="text-action" onClick={()=>setShowInvite(true)}><Plus size={14}/> Adicionar membro</button>
          </div>
          <div className="detail-section"><div className="detail-section-title">Ficheiros partilhados <span>0</span></div><div className="empty-files"><File size={19}/><span>Os ficheiros partilhados aparecem aqui.</span></div></div>
        </aside>
      </div>}

      {tab==="assistants"&&<section className="content-page assistant-page">
        <div className="page-heading"><div><span className="eyebrow">EQUIPA DIGITAL</span><h1>Assistentes IA</h1><p>Cinco especialistas virtuais para te acompanhar no trabalho.</p></div><span className="assistant-status">● Disponíveis neste dispositivo</span></div>
        <div className="assistant-workspace"><aside className="assistant-roster">{assistants.map(a=><button key={a.id} className={`assistant-card ${activeAssistant===a.id?"selected":""}`} onClick={()=>setActiveAssistant(a.id)}><Avatar name={a.name} color={a.color} size="lg"/><span><b>{a.name}</b><small>{a.dept}</small><em>{a.description}</em></span></button>)}</aside>
        {(()=>{const agent=assistants.find(a=>a.id===activeAssistant)||assistants[0],history=assistantHistories[agent.id]||[];return <section className="assistant-chat"><header className="assistant-chat-head"><Avatar name={agent.name} color={agent.color} size="lg"/><div><b>{agent.name}</b><small>{agent.role} · Assistente virtual</small></div><span className="assistant-online">● Online</span></header>
        <div className="assistant-messages">{history.length===0?<div className="assistant-welcome"><div className="assistant-orb"><Sparkles size={25}/></div><h2>Olá, sou {agent.name.split(" ")[0]}.</h2><p>{agent.description} Escreve a tua questão e vamos trabalhar nela juntos.</p><div className="assistant-suggestions">{(agent.id==="marta"?["Ajuda-me a organizar prioridades","Como estruturo um relatório?"]:agent.id==="paulo"?["Ajuda-me a criar um cronograma","Como distribuo tarefas?"]:agent.id==="ines"?["Quero melhorar uma interface","Como valido uma ideia?"]:agent.id==="ana"?["Como organizo um orçamento?","Como calculo uma margem?"]:["Ajuda-me a resolver um erro","Como estruturo uma API?"]).map(x=><button key={x} onClick={()=>setAssistantDraft(x)}>{x}</button>)}</div></div>:history.map(msg=><div key={msg.id} className={`assistant-message ${msg.mine?"mine":""}`}>{!msg.mine&&<Avatar name={agent.name} color={agent.color} size="xs"/>}<div><small>{msg.by} · {msg.time}</small><p>{msg.text}</p></div></div>)}</div>
        <form className="assistant-composer" onSubmit={sendAssistantMessage}><input value={assistantDraft} onChange={e=>setAssistantDraft(e.target.value)} placeholder={`Fala com ${agent.name.split(" ")[0]}...`}/><button type="submit" disabled={!assistantDraft.trim()}><Send size={17}/></button></form><small className="assistant-disclaimer">Assistente local de apoio. Não executa acções nem acede a dados da empresa. Confirma informações críticas.</small></section>})()}</div>
      </section>}
      {tab==="people"&&<section className="content-page"><div className="page-heading"><div><span className="eyebrow">A EQUIPA</span><h1>Pessoas</h1><p>Encontra colegas e mantém a equipa ligada.</p></div><button className="primary-btn" onClick={()=>setShowInvite(true)}><Plus size={16}/> Convidar pessoa</button></div><div className="people-toolbar"><div className="search-field"><Search size={17}/><input value={searchPeople} onChange={e=>setSearchPeople(e.target.value)} placeholder="Pesquisar pessoas ou departamentos"/></div><span>{filteredPeople.length} pessoas visíveis{workspaceLoading?" · a sincronizar":""}</span></div><div className="people-grid">{filteredPeople.map(p=><article className="person-card" key={p.name}><div className="person-card-top"><Avatar name={p.name} color={p.color} size="xl" online={p.online}/><button className="icon-btn" onClick={()=>notify("Perfil de membro") }><MoreHorizontal size={18}/></button></div><h3>{p.name}</h3><p>{p.role}</p><div className="person-card-foot"><span>{p.dept}</span><i className={p.online?"online-label":""}>{p.online?"Online":"Offline"}</i></div><button className="outline-btn" onClick={()=>{const c=chats.find(x=>x.name===p.name);if(c)openChat(c.id);else{setNewType("direct");setNewTitle(p.name);setNewMemberIds(p.userId?[p.userId]:[]);setShowNew(true);}}}><MessageCircle size={15}/> Mensagem</button></article>)}</div>{filteredPeople.length===0&&<div className="files-empty"><h3>Ainda não há membros</h3><p>Os membros reais aparecerão aqui quando forem convidados e aceitarem o convite.</p></div>}</section>}

      {tab==="departments"&&<section className="content-page"><div className="page-heading"><div><span className="eyebrow">ESTRUTURA</span><h1>Departamentos</h1><p>Organização clara, equipas alinhadas.</p></div><button className="primary-btn" onClick={remoteMode?handleCreateDepartment:()=>notify("Inicia sessão para gerir departamentos.")}><Plus size={16}/> Novo departamento</button></div><div className="department-grid">{(remoteMode?departments.map(d=>[d.name,"Departamento","#d8b45b"]):[]).map(d=><article className="department-card" key={d[0]}><div className="department-icon" style={{"--dept-color":d[2]}}><BriefcaseBusiness size={20}/></div><h3>{d[0]}</h3><p>{d[1]}</p><div className="department-bottom"><span>Ver equipa <ChevronRight size={14}/></span><button className="icon-btn" onClick={()=>notify("Gestão de departamento") }><MoreHorizontal size={18}/></button></div></article>)}</div></section>}

      {tab==="files"&&<section className="content-page"><div className="page-heading"><div><span className="eyebrow">BIBLIOTECA</span><h1>Ficheiros</h1><p>Documentos partilhados da organização.</p></div><button className="primary-btn" onClick={()=>notify("O armazenamento privado será activado após validar as políticas Storage.")}><Upload size={16}/> Carregar ficheiro</button></div><div className="files-empty"><div><FileText size={30}/></div><h3>A tua biblioteca começa aqui</h3><p>Quando os membros partilharem documentos nas conversas, os ficheiros aparecerão nesta área.</p><span><ShieldCheck size={14}/> Armazenamento privado planeado</span></div></section>}
    </main>

    {showSettings&&<div className="modal-backdrop" onMouseDown={e=>{if(e.target===e.currentTarget)setShowSettings(false)}}><section className="settings-modal">
      <div className="modal-head"><div><span className="eyebrow">PERSONALIZAÇÃO</span><h2>Definições</h2></div><button className="icon-btn" onClick={()=>setShowSettings(false)}><X size={19}/></button></div>
      <div className="settings-layout"><nav className="settings-nav"><button className={settingsTab==="appearance"?"active":""} onClick={()=>setSettingsTab("appearance")}><Palette size={16}/> Aparência</button><button className={settingsTab==="account"?"active":""} onClick={()=>setSettingsTab("account")}><UserRound size={16}/> Conta</button><button className={settingsTab==="security"?"active":""} onClick={()=>setSettingsTab("security")}><ShieldCheck size={16}/> Segurança</button></nav>
      <div className="settings-body">{settingsTab==="appearance"?<>
        <div className="setting-block"><h3>Tema da aplicação</h3><p>Escolhe o ambiente de trabalho.</p><div className="theme-options"><button className={theme==="dark"?"chosen":""} onClick={()=>setTheme("dark")}><Moon size={19}/><span>Escuro</span></button><button className={theme==="light"?"chosen":""} onClick={()=>setTheme("light")}><Sun size={19}/><span>Claro</span></button><button className={theme==="midnight"?"chosen":""} onClick={()=>setTheme("midnight")}><Sparkles size={19}/><span>Midnight</span></button></div></div>
        <div className="setting-block"><h3>Cor de destaque</h3><p>Personaliza os detalhes e os controlos.</p><div className="palette-row">{palettes.map(p=><button key={p.name} title={p.name} className={accent===p.accent?"selected":""} style={{"--swatch":p.accent}} onClick={()=>setAccent(p.accent)}/>)}</div></div>
        <div className="setting-block"><h3>Fundo do workspace</h3><p>Usa um ambiente subtil ou a tua própria imagem.</p><div className="wallpaper-options"><button className={wallpaperMode==="aurora"&&!wallpaper?"chosen":""} onClick={clearWallpaper}><span className="wallpaper-swatch aurora-swatch"/><b>Aurora</b></button><button className={wallpaperMode==="graphite"&&!wallpaper?"chosen":""} onClick={()=>{setWallpaper("");setWallpaperMode("graphite")}}><span className="wallpaper-swatch graphite-swatch"/><b>Grafite</b></button><button className={wallpaperMode==="nebula"&&!wallpaper?"chosen":""} onClick={()=>{setWallpaper("");setWallpaperMode("nebula")}}><span className="wallpaper-swatch nebula-swatch"/><b>Nebulosa</b></button><button className={wallpaper?"chosen":""} onClick={()=>wallpaperRef.current?.click()}><span className="wallpaper-swatch custom-swatch"><Upload size={17}/></span><b>Minha imagem</b></button></div><input ref={wallpaperRef} type="file" accept="image/*" hidden onChange={e=>setWallpaperFile(e.target.files?.[0])}/>{wallpaper&&<button className="remove-wallpaper" onClick={clearWallpaper}><Trash2 size={14}/> Remover imagem personalizada</button>}</div>
        <div className="setting-block"><div className="range-heading"><div><h3>Transparência dos painéis</h3><p>Controla a intensidade do efeito de vidro.</p></div><b>{Math.round(glass*100)}%</b></div><input className="range-input" type="range" min="0.55" max="1" step="0.05" value={glass} onChange={e=>setGlass(Number(e.target.value))}/></div>
      </>:settingsTab==="account"?<div className="setting-block"><h3>Conta e perfil</h3><p>{user?.email||"Estás a usar a pré-visualização local."}</p><button className="outline-btn" onClick={()=>{setShowSettings(false);setShowAuth(true)}}><LockKeyhole size={15}/> {user?"Gerir sessão":"Ligar conta empresarial"}</button></div>:<div className="setting-block"><h3>Segurança empresarial</h3><p>Autenticação Supabase activa, permissões multiempresa e políticas RLS aplicadas. A conta proprietária é reconhecida no servidor após confirmação do e-mail.</p><div className="security-note"><ShieldCheck size={19}/><span><b>{platformOwner?"Proprietário principal verificado":"Acesso protegido por convite"}</b><small>Os convites são individuais, associados ao e-mail e expiram em 7 dias.</small></span></div></div>}</div></div>
      <div className="modal-foot"><span>As preferências visuais são guardadas neste dispositivo.</span><button className="primary-btn" onClick={()=>setShowSettings(false)}>Concluído</button></div>
    </section></div>}

    {showAuth&&<div className="modal-backdrop"><section className="auth-modal"><button className="icon-btn auth-close" onClick={()=>setShowAuth(false)}><X size={19}/></button><div className="auth-brand"><div className="brand-mark">F<span>.</span></div><span>FEI ACTIONS</span></div><h2>{authMode==="signup"?"Criar conta":"Bem-vindo de volta"}</h2><p>Entra no workspace empresarial com segurança. A conta Kelsonkeyzzy1@gmail.com é reservada ao proprietário principal e só recebe privilégios após confirmação do e-mail.</p><form onSubmit={handleAuth}>{authMode==="signup"&&<label>Nome completo<input value={authName} onChange={e=>setAuthName(e.target.value)} required placeholder="O teu nome"/></label>}<label>Email empresarial<input type="email" value={authEmail} onChange={e=>setAuthEmail(e.target.value)} required placeholder="nome@empresa.com"/></label><label>Palavra-passe<input type="password" value={authPassword} onChange={e=>setAuthPassword(e.target.value)} required minLength={6} placeholder="Mínimo 6 caracteres"/></label><label>Código de convite (opcional)<input value={inviteCode} onChange={e=>setInviteCode(e.target.value)} placeholder="Cola o código recebido"/></label>{authError&&<div className="auth-error">{authError}</div>}<button className="primary-btn auth-submit" disabled={authBusy}>{authBusy?"A processar...":authMode==="signup"?"Criar conta":"Iniciar sessão"}</button></form><button className="auth-switch" onClick={()=>{setAuthMode(authMode==="signup"?"signin":"signup");setAuthError("")}}>{authMode==="signup"?"Já tens conta? Iniciar sessão":"Ainda não tens conta? Criar conta"}</button></section></div>}

    {showCompanySetup&&<div className="modal-backdrop"><section className="new-modal"><div className="modal-head"><div><span className="eyebrow">CONFIGURAÇÃO INICIAL</span><h2>Criar empresa</h2></div><button className="icon-btn" onClick={()=>setShowCompanySetup(false)}><X size={19}/></button></div><p className="modal-description">Cria o primeiro espaço empresarial. O teu utilizador será o proprietário.</p><form onSubmit={handleCreateCompany}><label>Nome da empresa<input value={companyName} onChange={e=>{setCompanyName(e.target.value);setCompanySlug(e.target.value.toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g,"").replace(/[^a-z0-9]+/g,"-").replace(/^-|-$/g,""))}} required minLength={2}/></label><label>Identificador<input value={companySlug} onChange={e=>setCompanySlug(e.target.value)} required pattern="[a-z0-9][a-z0-9-]{1,62}"/></label>{workspaceError&&<div className="auth-error">{workspaceError}</div>}<div className="new-modal-foot"><button type="submit" className="primary-btn" disabled={companyBusy}>{companyBusy?"A criar...":"Criar workspace"}</button></div></form></section></div>}
    {showInvite&&<div className="modal-backdrop"><section className="new-modal"><div className="modal-head"><div><span className="eyebrow">EQUIPA</span><h2>Convidar pessoa</h2></div><button className="icon-btn" onClick={()=>{setShowInvite(false);setInviteToken("")}}><X size={19}/></button></div><form onSubmit={handleCreateInvite}><label>Email empresarial<input type="email" value={inviteEmail} onChange={e=>setInviteEmail(e.target.value)} required placeholder="colega@empresa.com"/></label><label>Papel<select value={inviteRole} onChange={e=>setInviteRole(e.target.value)}><option value="member">Membro</option><option value="manager">Gestor</option><option value="admin">Administrador</option></select></label><button type="submit" className="primary-btn" disabled={inviteBusy}>{inviteBusy?"A gerar convite...":"Gerar código de convite"}</button></form>{inviteToken&&<div className="invite-token"><small>Partilha este código com a pessoa convidada. Expira em 7 dias.</small><code>{inviteToken}</code><button className="outline-btn" onClick={()=>navigator.clipboard?.writeText(inviteToken).then(()=>notify("Código copiado."))}>Copiar código</button></div>}</section></div>}
    {showNew&&<div className="modal-backdrop"><section className="new-modal"><div className="modal-head"><div><span className="eyebrow">COMEÇAR A COLABORAR</span><h2>Nova conversa</h2></div><button className="icon-btn" onClick={()=>setShowNew(false)}><X size={19}/></button></div><label>Tipo de conversa<select value={newType} onChange={e=>{setNewType(e.target.value);setNewMemberIds([])}}><option value="group">Grupo</option><option value="direct">Privada</option></select></label><label>{newType==="group"?"Nome do grupo":"Nome da pessoa"}<input value={newTitle} onChange={e=>setNewTitle(e.target.value)} placeholder={newType==="group"?"Ex.: Equipa de projecto":"Ex.: Marta Silva"}/></label><label>Departamento<select value={newDept} onChange={e=>setNewDept(e.target.value)}><option>Geral</option><option>Operações</option><option>Produto</option><option>Financeiro</option><option>Administração</option><option>Tecnologia</option></select></label>{remoteMode&&<div className="invite-member-list"><b>Participantes</b>{companyMembers.filter(m=>m.userId!==user?.id&&m.status==="active").map(m=><label key={m.userId}><input type="checkbox" checked={newMemberIds.includes(m.userId)} onChange={e=>setNewMemberIds(prev=>e.target.checked?(newType==="direct"?[m.userId]:[...prev,m.userId]):prev.filter(id=>id!==m.userId))}/>{m.name} · {m.role}</label>)}{companyMembers.filter(m=>m.userId!==user?.id&&m.status==="active").length===0&&<small>Convida primeiro os teus colegas na área Pessoas.</small>}</div>}<div className="new-modal-foot"><button className="outline-btn" onClick={()=>setShowNew(false)}>Cancelar</button><button className="primary-btn" disabled={!newTitle.trim()||(remoteMode&&!newMemberIds.length)} onClick={createChat}><Plus size={15}/> Criar conversa</button></div><small className="local-warning">{remoteMode?"Conversa guardada no workspace empresarial.":"Esta criação é apenas local nesta pré-visualização."}</small></section></div>}

    {showProfile&&<div className="modal-backdrop profile-backdrop" onMouseDown={e=>{if(e.target===e.currentTarget)setShowProfile(false)}}><section className="profile-modal"><button className="icon-btn profile-close" onClick={()=>setShowProfile(false)}><X size={18}/></button><Avatar name={user?.user_metadata?.full_name||"Kelson"} color={accent} size="xl"/><h3>{user?.user_metadata?.full_name||"Kelson"}</h3><p>{user?.email||"Administrador local"}</p>{platformOwner&&<small className="owner-account-label">PROPRIETÁRIO PRINCIPAL VERIFICADO</small>}<div className="profile-actions"><button onClick={()=>{setShowProfile(false);setShowSettings(true)}}><Settings size={16}/> Definições</button><button onClick={()=>{setShowProfile(false);setShowAuth(true)}}><LockKeyhole size={16}/> {user?"Conta":"Iniciar sessão"}</button><button onClick={logout}><LogOut size={16}/> Terminar sessão</button></div></section></div>}

    
    {toast&&<div className="toast"><CheckCircle2 size={17}/>{toast}</div>}
    
  </div>;
}

createRoot(document.getElementById("root")).render(<App/>);

if ("serviceWorker" in navigator && import.meta.env.PROD) {
  window.addEventListener("load", () => navigator.serviceWorker.register("/sw.js").catch(() => {}));
}
