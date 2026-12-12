# FEI Actions Company

Workspace de comunicação empresarial multiempresa para Android e desktop. Identidade Black & Gold, interface responsiva e personalização de tema/fundo.

## Implementado nesta fundação

- React + Vite, PWA e Capacitor Android.
- Tema escuro, claro e Midnight; cores de destaque; fundos Aurora, Grafite, Nebulosa e imagem pessoal.
- Supabase Auth com sessões persistentes.
- Criação de empresas e alternância entre workspaces.
- Convites por código de uso único, com validade de 7 dias e validação do email da conta convidada.
- Conversas privadas e de grupo, com criação atómica de participantes.
- Mensagens persistentes, realtime, respostas, edição e eliminação lógica.
- Upload privado de anexos por conversa, com URLs assinadas temporárias.
- Gestão inicial de departamentos.
- Isolamento multiempresa por RLS e funções privilegiadas no schema não exposto `private`.
- Workflow GitHub Actions para gerar APK de debug.

## Estado actual

A fundação multiempresa está aplicada no projecto Supabase `fei-actions-company`. As tabelas `fei_*` foram criadas sem apagar o esquema legado. As tabelas novas têm RLS activo.

O frontend está ligado ao Supabase através de uma chave publishable, concebida para cliente. A segurança dos dados depende das políticas RLS e das funções RPC verificadas no servidor. Não existe qualquer chave `service_role` no cliente.

## O que ainda precisa de validação funcional

- Teste de ponta a ponta com duas contas reais e duas empresas.
- Verificação de email e recuperação de palavra-passe no fluxo Auth.
- Testes de convites com emails reais.
- Testes de anexos em Android, incluindo ficheiros grandes e ligações expiradas.
- Testes de isolamento multiempresa com utilizadores membro, manager, admin e owner.
- Estados de leitura, reacções e pesquisa completa ainda não estão ligados à interface.
- Notificações push, chamadas e sincronização offline de mensagens ainda não estão implementadas.
- Gestão de papéis e suspensão de membros existe no backend, mas falta a interface administrativa.
- O separador Ficheiros ainda precisa de uma biblioteca global; os anexos já aparecem nas conversas.

As mensagens de demonstração locais só aparecem quando não há sessão autenticada. Não são sincronizadas nem devem ser usadas como dados empresariais.

## Executar localmente

```bash
npm install
cp .env.example .env.local
npm run dev
```

O cliente já tem URL e chave publishable do projecto como valores predefinidos. Para outro ambiente, define `VITE_SUPABASE_URL` e `VITE_SUPABASE_ANON_KEY`. Nunca uses `service_role`, secret keys ou credenciais administrativas no frontend.

## Banco de dados

Migrações versionadas em `supabase/migrations/`:
1. Núcleo multiempresa com nomes `fei_*`.
2. Restrições de execução de funções.
3. Storage privado e Realtime.
4. Edição/eliminação de mensagens e reforço do Storage.
5. Metadados de anexos privados.
6. Correcção da aceitação de convites.
7. Reforço das funções administrativas legadas.
8. Migração dos helpers de RLS para o schema não exposto `private`.
9. Índices para chaves estrangeiras e optimização das políticas RLS.
10. Paths de Storage limitados ao uploader e administradores.
11. Grants explícitos de menor privilégio para todas as tabelas FEI.

As migrações 0001 a 0011 foram aplicadas no projecto Supabase conectado. O esquema antigo foi preservado. O advisor ainda assinala avisos para RPCs SECURITY DEFINER que são intencionalmente chamadas pela aplicação autenticada; não há execução anónima dessas RPCs. As funções administrativas legadas `approve` e `reject` já não podem ser executadas por utilizadores autenticados.

## Android

O workflow `.github/workflows/android-build.yml` gera um APK de debug em GitHub Actions. Os artefactos ficam em Actions > execução do workflow > Artifacts. APK de debug serve para testes, não é uma versão assinada para distribuição pública.
