# FEI Actions Company

Aplicação de comunicação empresarial multiempresa, com identidade visual Black & Gold, fundo personalizável, PWA e empacotamento Android via Capacitor.

## O que já está implementado
- Interface React responsiva para Android e desktop.
- Área de mensagens, pessoas, departamentos e ficheiros.
- Preferências locais: tema escuro/claro/Midnight, cores de destaque, fundos Aurora/Grafite/Nebulosa e imagem própria.
- Demonstração local para experimentar a interface sem credenciais.
- Serviço Supabase separado para empresas, conversas, mensagens, departamentos, membros e Realtime.
- Esquema multiempresa isolado com prefixo `fei_*` para coexistir com as tabelas legadas.
- Workflow GitHub Actions que compila e publica um APK de debug como artefacto.

## Estado real
O APK de debug já foi compilado com sucesso pelo GitHub Actions. A aplicação ainda não está pronta para uso empresarial real: o serviço Supabase precisa de configuração e a integração completa na interface, e a migração SQL segura ainda não foi aplicada ao projeto.

As conversas que aparecem sem backend configurado são dados de demonstração guardados no dispositivo. Não as uses para comunicações reais nem assumas que são sincronizadas entre utilizadores.

## Executar localmente

```bash
npm install
cp .env.example .env.local
npm run dev
```

Configura `VITE_SUPABASE_URL` e `VITE_SUPABASE_ANON_KEY` com a URL do projeto e a chave publicável/anon do Supabase. Nunca uses `service_role`, secret keys ou tokens administrativos no frontend.

## Banco de dados e segurança

O projeto Supabase atual já tem tabelas e políticas legadas. A migração `supabase/migrations/0001_initial_multi_tenant.sql` usa nomes `fei_*` para não colidir com as tabelas antigas, mas ainda deve ser validada numa instância de staging e aplicada apenas depois de backup. Não aplicar cegamente em produção.

A migração contém:
- Empresas, perfis, membros, departamentos, conversas, participantes, mensagens, leituras, reações e convites.
- RLS em todas as tabelas da aplicação.
- RPCs para criação atómica de empresas e conversas e gestão restrita de membros.
- Storage privado com validação do prefixo da empresa.
- Proteção contra auto-entrada em conversas e auto-elevação de papel.

Antes de produção, testar isolamento entre duas empresas, papéis, suspensão de membros, convites, anexos, Realtime e recuperação de conta.

## Android

O workflow `.github/workflows/android-build.yml` gera um APK de debug. Os APKs estão disponíveis em Actions > workflow run > Artifacts. Um APK de debug é adequado para testes, não é uma versão assinada para distribuição pública.

## Primeira empresa

A primeira organização será **FEI Actions**. O modelo suporta empresas adicionais sem partilha de dados entre tenants.
