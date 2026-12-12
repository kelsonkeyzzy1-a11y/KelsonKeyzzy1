# FEI Actions Company

Plataforma de comunicação empresarial multiempresa, preparada para Android e desktop (PWA), com interface Black & Gold e backend Supabase.

## Estado atual

Esta é a fundação arquitetural inicial. **Ainda não é uma aplicação pronta para produção.** A migração SQL está versionada, mas não foi aplicada nem validada no projeto Supabase. A interface completa, autenticação, convites, realtime, armazenamento e testes end-to-end são etapas seguintes.

## Estrutura

- `supabase/migrations/0001_initial_multi_tenant.sql`: esquema inicial multi-tenant, papéis, políticas RLS e bucket privado.
- `src/services/supabase.example.js`: exemplo de configuração segura do cliente.
- `ARCHITECTURE.md`: decisões, modelo de segurança e plano de implementação.
- `legacy-reference/`: reservado para preservar protótipos anteriores sem os misturar com a nova arquitetura.

## Requisitos previstos

- Empresas isoladas por tenant.
- Papéis: owner, admin, manager e member.
- Departamentos, convites e estados de adesão.
- Conversas privadas e grupos.
- Mensagens, anexos, respostas, leituras e reações.
- Pesquisa, edição e eliminação de mensagens.
- Realtime e PWA responsiva.
- Tema preto e dourado.

## Desenvolvimento local

1. Criar um projeto Supabase.
2. Configurar as variáveis públicas do cliente no ambiente de desenvolvimento.
3. Rever e testar a migração em ambiente descartável antes de a aplicar.
4. Implementar a aplicação web/PWA e os fluxos de autenticação.

Nunca colocar `service_role`, chaves secretas ou credenciais administrativas no frontend.

## Primeiro tenant

A primeira empresa será **FEI Actions**. O modelo não deve assumir que existe apenas uma empresa: todos os dados empresariais têm de estar associados a `company_id` e protegidos por RLS.

## Licença

A definir pelo proprietário do projeto.
