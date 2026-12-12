# FEI Actions Company

Workspace de comunicação empresarial multiempresa, com interface Black & Gold personalizável, PWA e preparação para Android.

## Estado desta versão

A branch `app-foundation` contém agora a primeira implementação da interface React/Vite:
- Workspace responsivo com navegação por mensagens, pessoas, departamentos e ficheiros.
- Conversas locais de demonstração, criação de conversas e envio local de mensagens.
- Personalização de tema escuro/claro/midnight, cor de destaque, fundos predefinidos e imagem própria.
- Preferências e conversas de demonstração guardadas no dispositivo.
- Formulário de autenticação Supabase preparado, usando apenas URL e chave pública.
- Manifest e service worker para instalação PWA e cache básico do shell.
- Configuração Capacitor e workflow GitHub Actions para gerar APK de debug.

**Atenção:** esta versão ainda é uma fundação de interface e não deve receber dados empresariais reais. As conversas de demonstração são locais; mensagens, convites, membros, anexos e departamentos ainda não estão ligados ao backend. O formulário Supabase Auth só funciona depois de configurar as variáveis públicas e validar os fluxos de autenticação. A migração multiempresa existente não foi aplicada.

## Desenvolvimento

```bash
npm install
cp .env.example .env.local
npm run dev
```

Preenche `VITE_SUPABASE_URL` e `VITE_SUPABASE_ANON_KEY` com a URL e a chave publicável/anon do projeto Supabase. Nunca coloques uma chave `service_role` ou secret no frontend.

## Android

O workflow `.github/workflows/android-build.yml` constrói um APK de debug em GitHub Actions. O APK só deve ser distribuído depois de confirmar que o workflow terminou com sucesso e de testar a instalação e os fluxos num dispositivo real.

## Segurança e backend

O projeto Supabase de destino já contém tabelas e políticas legadas. A migração `0001_initial_multi_tenant.sql` é apenas uma proposta inicial e precisa de reconciliação e revisão de RLS antes de qualquer aplicação. Não executar essa migração diretamente na base atual.

Antes de produção:
1. Fazer backup e mapear o esquema legado.
2. Corrigir as lacunas de autorização e integridade da proposta SQL.
3. Testar isolamento entre duas empresas e todos os papéis.
4. Implementar criação atómica de empresa/conversa, convites e gestão de membros.
5. Ligar mensagens, leituras, reações, pesquisa, anexos privados e realtime.
6. Fazer testes de segurança, acessibilidade e desempenho Android/desktop.

## Multiempresa

A primeira organização será **FEI Actions**. A arquitetura deve permitir outras empresas sem partilha acidental de dados.
