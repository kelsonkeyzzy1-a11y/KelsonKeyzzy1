# Arquitetura FEI Actions Company

## Princípios
1. Multiempresa desde a primeira migração.
2. Isolamento de dados no PostgreSQL com RLS, não apenas na interface.
3. Identidade autenticada via Supabase Auth.
4. Nenhum segredo administrativo no cliente.
5. Operações multi-registo atómicas no backend.
6. Primeira empresa FEI Actions; suporte a tenants independentes.

## Aplicação cliente
- React 19 + Vite.
- Design system próprio Black & Gold, responsivo.
- PWA com manifest e cache de shell.
- Capacitor para empacotamento Android.
- Preferências de aparência e fundo guardadas localmente.
- Modo de demonstração local claramente separado do backend real.

## Domínios
- Identidade: Supabase Auth e perfis globais.
- Empresas: tenants, membros, papéis, departamentos e convites.
- Mensagens: conversas, participantes, mensagens, leituras e reações.
- Ficheiros: bucket privado com autorização baseada na empresa e na conversa.

## Modelo de autorização
- owner: controlo da empresa e gestão de administradores.
- admin: gestão operacional da empresa.
- manager: gestão operacional limitada aos departamentos/conversas autorizados.
- member: participação normal.
- Estados: invited, active, suspended.
- A autorização deriva de registos internos protegidos, nunca de metadados editáveis pelo utilizador.

## Estado de implementação
- Interface React/Vite: primeira versão implementada na branch `app-foundation`.
- Tema e fundo personalizáveis: implementados localmente.
- Autenticação Supabase: formulário preparado, requer configuração e teste.
- Mensagens, convites, gestão real de membros, Storage e Realtime: por integrar.
- Esquema SQL multiempresa: proposta não aplicada; requer revisão de segurança.
- APK: workflow de build preparado, ainda não executado/verificado.

## Riscos que bloqueiam a migração atual
A migração inicial não deve ser aplicada sem corrigir:
- Política de inserção em conversation_members que permite auto-entrada em conversas.
- Possível auto-elevação de papel em company_members.
- Falta de operação atómica para criar conversa e inserir participantes.
- Integridade de reply_to_id entre empresas/conversas.
- Validação de membership nas políticas de reads e reactions.
- Restrições e validação de paths nas políticas de Storage.
- Auditoria das funções SECURITY DEFINER e grants.
- Conflitos com tabelas e políticas legadas já existentes no projeto.

## Critérios antes de produção
- Utilizador da empresa A não lê nem altera dados da empresa B.
- Membro suspenso perde acesso.
- Membro não se promove a papel superior.
- Anexos privados são inacessíveis fora da empresa/conversa.
- Criação de conversa e participantes é atómica.
- Todas as tabelas expostas têm RLS e políticas verificadas.
- Fluxos testados em dois tenants e todos os papéis.
