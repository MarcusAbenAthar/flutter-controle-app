# Migração local entre contas Firestore

## Política adotada

O conjunto local do app é compartilhado no aparelho. Portanto, autenticar uma conta diferente não prova que os dados locais pertencem a ela.

A partir desta correção:

- O app persiste um UID proprietário separado do marcador de migração.
- Um UID anônimo inicial só recebe a propriedade automática quando o conjunto local está vazio.
- Dados legados sem proprietário comprovado não são enviados automaticamente a uma conta.
- Uma conta diferente do proprietário não recebe os dados locais.
- Uma migração inicial só continua quando o UID proprietário coincide com o destino e a conta remota não contém lançamentos, corridas, fechamentos ou configuração do motorista.
- Se a conta de destino já contém dados, a migração é bloqueada. Nenhum documento remoto é sobrescrito.
- O espelhamento normal exige que proprietário local e UID de migração concluída coincidam com a conta autenticada.
- A tela Conta informa quando a sincronização foi bloqueada.

## Recuperação operacional

Quando a sincronização é bloqueada, os dados locais permanecem no aparelho e a autenticação não é desfeita. O usuário deve voltar à conta proprietária original para retomar o espelhamento. Dados legados sem proprietário comprovado ou conflitos com dados remotos exigem uma política explícita de mesclagem/transferência; esta correção não escolhe silenciosamente qual versão financeira vence.

## Limitações

- A política não implementa ainda uma mesclagem de conflitos entre dispositivos.
- O teste automatizado cobre a decisão pura de propriedade e sincronização; não substitui testes de integração com Firebase Emulator.
- A verificação de que o destino está vazio é uma leitura antes da gravação. Uma escrita concorrente de outro dispositivo entre a verificação e o upload ainda exige proteção transacional por documento para eliminar completamente a janela de corrida.
- O conjunto local permanece único por aparelho; não há isolamento físico de snapshots por UID.
- A outbox durável (achado A-03) continua pendente.

## Prova incluída

`test/services/politica_migracao_contas_test.dart` cobre:
- restauração com armazenamento local vazio;
- bloqueio de proprietário diferente;
- bloqueio de dados legados sem proprietário;
- bloqueio de destino remoto já preenchido;
- continuação da mesma conta após migração concluída;
- bloqueio do espelhamento quando UID proprietário/migrado não corresponde.
