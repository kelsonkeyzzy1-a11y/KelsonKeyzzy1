# Arquitetura FEI Actions Company

## Princípios

1. Multi-tenant desde a primeira migração.
2. Isolamento de dados no PostgreSQL com Row Level Security (RLS), não apenas na interface.
3. Identidade autenticada via Supabase Auth.
4. Nenhum segredo administrativo no cliente.
5. Operações multi-registo devem ser atómicas no backend.
6. A primeira empresa é FEI Actions, mas o produto suporta outras empresas sem alterações estruturais.

## Domínios

- **Identidade:** utilizadores Auth e perfis globais.
- **Empresas:** tenants, membros, papéis, departamentos e convites.
- **Mensagens:** conversas, participantes, mensagens, leituras e reações.
- **Ficheiros:** bucket privado com autorização baseada na empresa e na conversa.

## Modelo de autorização

- `owner`: controlo total da empresa e gestão de administradores.
- `admin`: gestão operacional da empresa, membros e departamentos.
- `manager`: gestão operacional limitada aos departamentos/conversas autorizados.
- `member`: participação normal em conversas e mensagens.
- Estados de membro: `invited`, `active`, `suspended`.

O papel nunca deve ser aceite a partir de metadados editáveis pelo próprio utilizador. A autorização deriva de registos internos protegidos e de funções SQL cuidadosamente limitadas.

## Isolamento multiempresa

Cada registo empresarial contém `company_id`. As políticas RLS verificam que o utilizador autenticado tem adesão ativa à empresa correspondente. Participantes de conversas também são verificados na mesma empresa.

## Ficheiros

Bucket privado `company-files`. Os caminhos devem incluir o identificador da empresa e a aplicação deve validar a associação ativa e o acesso à conversa. Não usar URLs públicas para anexos empresariais.

## Sequência de entrega

1. Rever migração e testar em projeto Supabase descartável.
2. Aplicar migração versionada ao projeto de destino após confirmação do estado e backup.
3. Validar RLS com utilizadores de duas empresas diferentes e papéis distintos.
4. Implementar onboarding/convites e criação atómica da primeira empresa.
5. Implementar interface Black & Gold responsiva.
6. Implementar mensagens, anexos e realtime.
7. Testes de segurança, acessibilidade e desempenho em Android e desktop.
8. Publicar PWA por HTTPS.

## Critérios mínimos antes de produção

- Um utilizador da empresa A não consegue ler ou alterar dados da empresa B.
- Um membro suspenso perde acesso imediatamente.
- Um membro não consegue atribuir a si próprio papéis superiores.
- Um utilizador não consegue aceder a anexos de outra empresa.
- Operações de criação de conversa e participantes são atómicas.
- Todas as tabelas expostas têm RLS ativa e políticas verificadas.
