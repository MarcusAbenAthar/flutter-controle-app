# Fênix — reescrita do Controle

A Fênix é a reescrita do Controle. Firebase Auth e Cloud Firestore são a fonte oficial dos dados. Não há SQLite/Drift próprio nem fallback que grave dados em outra base.

## Persistência e conectividade
O SDK móvel do Firestore fornece cache local e fila de escritas offline. O aplicativo observa o estado de sincronização e não confunde uma escrita pendente com confirmação do servidor. Sem UID autenticado, não lê nem grava dados de usuário. Não há migração automática entre contas.

## Estado
- Branch criada diretamente de `main`.
- Núcleo inicial de domínio, sessão Firebase, repositório Firestore de corridas e catálogo de regressões adicionados.
- Arquitetura alterada para Firebase-first.
- Demais coleções, regras de campo, migração, backup, leitor Android e telas ainda em implementação.
- CI anterior falhou no gate de formatação; a nova execução deve validar formatação, análise e testes.

## Executar
Dentro de `fenix/`:
```sh
flutter pub get
dart format --output=none --set-exit-if-changed lib test
flutter analyze --fatal-infos --fatal-warnings
flutter test --reporter expanded
```
O CI executa os mesmos comandos com Flutter 3.50.4.
