# Fênix — reescrita do Controle

A Fênix é a reescrita do Controle. Firebase Auth e Cloud Firestore são a fonte oficial dos dados. Não há SQLite/Drift próprio nem fallback que grave dados em outra base.

## Persistência e conectividade
O SDK móvel do Firestore fornece cache local e fila de escritas offline. O aplicativo observa o estado de sincronização e não confunde uma escrita pendente com confirmação do servidor. Sem UID autenticado, não lê nem grava dados de usuário. Não há migração automática entre contas.

## Estado
- Branch criada diretamente de `main`.
- Núcleo inicial de domínio e catálogo de regressões adicionados.
- Arquitetura alterada para Firebase-first.
- Repositório Firestore, regras próprias, migração e telas ainda em implementação.
- CI anterior falhou no gate de formatação; análise e testes não chegaram a executar nessa run.

## Executar
Dentro de `fenix/`:
```sh
flutter pub get
dart format --output=none --set-exit-if-changed lib test
flutter analyze --fatal-infos
flutter test --reporter expanded
```
O CI deve executar os mesmos comandos com a versão Flutter fixada no workflow.
