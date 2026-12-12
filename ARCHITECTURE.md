# Arquitectura FEI Actions Company

## Princípios
- Multiempresa desde a origem.
- Isolamento no PostgreSQL por RLS, nunca apenas pela interface.
- Supabase Auth como identidade.
- Cliente usa apenas chave publishable.
- RPCs SECURITY DEFINER com validação explícita e schema `private` para helpers de autorização.
- Primeira empresa: FEI Actions.

## Cliente
- React 19 + Vite.
- Design system Black & Gold responsivo.
- PWA com cache de shell.
- Capacitor para Android.
- Preferências locais de tema, cor, transparência e fundo.
- Modo demonstração local separado do workspace autenticado.

## Dados
As tabelas da aplicação usam o prefixo `fei_*` para coexistir com o esquema legado:
- Perfis, empresas, membros, convites e departamentos.
- Conversas, participantes, mensagens, leituras, reacções e anexos.
- Storage privado `fei-company-files`.
- Realtime na tabela `fei_messages`.

## Autorização
- owner: controlo integral da empresa.
- admin: gestão operacional, sem auto-elevação a owner.
- manager: papel reservado para gestão operacional futura.
- member: participação normal.
- estados: invited, active, suspended.
- membros suspensos perdem acesso através das funções de autorização.
- convites expiram em 7 dias, guardam hash do token e validam o email autenticado.
- criação de conversa é atómica e valida todos os participantes activos na mesma empresa.
- edição de mensagem só pelo autor; eliminação pelo autor ou owner/admin.
- anexos usam paths company/conversation e Storage RLS verifica ambos.

## Estado implementado
- Auth, criação de empresa, convites por código, conversas, mensagens, Realtime, anexos, edição/eliminação e departamentos ligados ao Supabase.
- Personalização visual persistida localmente.
- APK de debug gerado em GitHub Actions.
- Ainda pendente: validação ponta a ponta em dispositivo real, estados de leitura, reacções, pesquisa completa, notificações push, chamadas, sincronização offline e UI administrativa de papéis.

## Migrações aplicadas
`0001_initial_multi_tenant.sql` até `0008_move_security_helpers_private.sql`. As migrações são aditivas e não removem as tabelas legadas. As funções mutáveis antigas `approve` e `reject` foram bloqueadas para chamadas de clientes.

## Critérios antes de produção
- Testar duas empresas e contas independentes.
- Testar owner/admin/manager/member e suspensão.
- Verificar convites com email errado, expirado e já usado.
- Verificar anexos com utilizador fora da conversa.
- Testar recuperação de conta, Realtime e falhas de rede.
- Preparar assinatura de release e política de backup/monitorização.
