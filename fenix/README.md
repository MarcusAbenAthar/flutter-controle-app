# Fênix — reescrita do Controle

Este diretório contém a nova implementação, isolada do aplicativo legado durante a migração. A branch `fênix` nasce da `main`; o app original permanece intacto até que cada módulo novo tenha paridade, migração de dados e validação demonstradas.

## Regras de migração

- O legado é referência de comportamento e formato de dados, não fonte de arquitetura.
- Nenhuma regra financeira pode depender dos valores de exemplo de um motorista.
- Valores monetários são inteiros em centavos; distâncias são inteiros em metros; instantes são epoch UTC.
- Oferta é candidata efêmera. Somente evidência positiva de aceite cria corrida.
- Eventos de Uber e 99 são isolados por plataforma; eventos repetidos e fora de ordem são esperados.
- Dados pessoais de passageiro e endereços completos nunca entram em modelos persistidos, logs, backup ou nuvem.
- O OCR é fallback local quando a árvore de acessibilidade não contém os dados necessários.
- Acessibilidade é passiva: nunca clicar, aceitar, recusar ou manipular apps de terceiros.
- Persistência local é fonte operacional; sincronização remota será uma outbox durável, idempotente e vinculada ao UID capturado.
- Não existe corte de versão sem migração reversível/backup verificado e teste de compatibilidade.

## Estado

Fase 0 — branch e inventário: concluída.
Fase 1 — núcleo de domínio puro e invariantes financeiras/ciclo: iniciada.
Fases seguintes — persistência/migração, captura Android, sincronização, interface, relatórios, orçamento, conta/backup, validação e corte: pendentes.

Não declarar o leitor pronto antes de prova real: pelo menos 30 corridas em pelo menos 3 dias, >=95% completas com início/fim/valor, zero duplicadas, zero PII persistida e serviço vivo após reinício/atualização.

## Executar

Dentro deste diretório, com Flutter instalado:

```sh
flutter pub get
dart format lib test
flutter analyze
flutter test
```

A execução desses comandos ainda não foi realizada neste ambiente remoto.
