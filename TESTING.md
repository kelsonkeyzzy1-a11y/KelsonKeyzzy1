# Teste inicial da FEI Actions

## Instalação
1. Abre a execução do workflow Android em GitHub Actions.
2. Na secção **Artifacts**, descarrega `fei-actions-debug-apk`.
3. Extrai o ZIP e instala `app-debug.apk` no Android.
4. Se o Android pedir, autoriza temporariamente a instalação a partir da aplicação usada para abrir o ficheiro.

## Primeira conta
1. Abre FEI Actions.
2. Toca em Perfil > Iniciar sessão > Criar conta.
3. Usa um email a que tenhas acesso e confirma-o, caso o Supabase peça confirmação.
4. Depois de entrares, cria a empresa **FEI Actions**. A primeira conta que cria a empresa fica como owner.

## Teste com uma segunda conta
1. Na área Pessoas, escolhe Convidar pessoa.
2. Introduz o email da segunda conta e gera o código.
3. Partilha o código em privado com a pessoa convidada.
4. Na segunda instalação/conta, cola o código no campo **Código de convite** ao criar conta ou iniciar sessão.
5. Cria uma conversa privada ou de grupo e confirma que ambos conseguem trocar mensagens.

## Testes de interface
- Em Definições > Aparência, alterna tema, cor e fundos.
- Carrega uma imagem própria com menos de 5 MB para o fundo.
- Na conversa, testa respostas, edição, eliminação e anexos até 5 MB.
- Cria um departamento.
- Se tiveres mais de uma empresa, toca no selector do workspace para alternar.

## Limites conhecidos desta versão
Ainda faltam reacções, recibos de leitura, pesquisa integral, notificações push, chamadas, fila offline de mensagens, biblioteca global de ficheiros e painel completo de gestão de papéis.

Esta é uma versão de teste. Antes de usar documentos ou conversas sensíveis, valida o isolamento com duas contas reais e confirma que um membro de uma empresa não consegue aceder a outra empresa.
