# Migração local entre contas Firestore

## Política adotada

O conjunto local do app é compartilhado no aparelho. Portanto, autenticar uma conta diferente não prova que os dados locais pertencem a ela.

A partir desta correção:

- O app persiste um UID proprietário separado do marcador de migração.
- Um UID anônimo inicial só recebe a propriedade automática quando o conjunto local está vazio.
- Dados legados sem proprietário comprovado não são enviados automaticamente a uma conta.
- Uma conta diferente do proprietário não recebe os dados locais.
- Uma migração inicial só continua quando o UID proprietário coincide com o destino. Cada documento é gravado em transação create-only: criado se ausente, mantido se já existir idêntico, e tratado como conflito se existir divergente.
- Documento remoto divergente bloqueia a migração. Nenhum documento remoto é sobrescrito.
- O espelhamento normal exige que proprietário local e UID de migração concluída coincidam com a conta autenticada.
- A tela Conta informa quando a sincronização foi bloqueada.

## Recuperação operacional

Quando a sincronização é bloqueada, os dados locais permanecem no aparelho e a autenticação não é desfeita. O usuário deve voltar à conta proprietária original para retomar o espelhamento. Dados legados sem proprietário comprovado ou conflitos com dados remotos exigem uma política explícita de mesclagem/transferência; esta correção não escolhe silenciosamente qual versão financeira vence.

## Limitações

- A política não implementa ainda uma mesclagem de conflitos entre dispositivos.
- O teste automatizado cobre a decisão pura de propriedade e sincronização; não substitui testes de integração com Firebase Emulator.
- A migração de várias coleções não é uma transação global. Se houver conflito após alguns documentos terem sido criados, esses documentos idênticos permanecem; uma nova tentativa é idempotente, mas o conflito divergente exige reconciliação manual.
- O conjunto local permanece único por aparelho; não há isolamento físico de snapshots por UID.
- A outbox durável (achado A-03) está fiada no mesmo repositório: escrita cujo conjunto local pertence comprovadamente a outra conta nem vira operação; sem dono/migração comprovados para o UID logado, a drenagem segura as operações na caixa em vez de enviá-las. Na restauração de aparelho vazio, pendências antigas do UID restaurado são expurgadas para não sobrescrever o snapshot baixado.

## Prova incluída

`test/services/politica_migracao_contas_test.dart` cobre:
- restauração com armazenamento local vazio;
- bloqueio de proprietário diferente;
- bloqueio de dados legados sem proprietário;
- retomada de migração parcial da mesma conta;
- documento de migração: criar se ausente, manter se idêntico, conflito se divergente;
- bloqueio do espelhamento quando UID proprietário/migrado não corresponde.
