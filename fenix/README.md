# Fênix — reescrita do Controle

A Fênix é a reescrita do Controle. Firebase Auth e Cloud Firestore são a fonte oficial dos dados. Não há SQLite/Drift próprio nem fallback que grave dados em outra base.

## Persistência e conectividade
O SDK móvel do Firestore fornece cache local e fila de escritas offline. O aplicativo observa o estado de sincronização e não confunde uma escrita pendente com confirmação do servidor. Sem UID autenticado, não lê nem grava dados de usuário. Não há migração automática entre contas.

## Estado
- Branch criada diretamente de `main`; `main` permanece intacta.
- Implementados núcleo inicial de domínio, autenticação Firebase, repositório de corridas e repositórios de lançamentos, fechamentos e configuração.
- Valores financeiros do novo esquema são armazenados em centavos inteiros; distância em metros.
- Regras Firestore com allowlists, limites e isolamento por UID.
- Máquina de estados de corrida monotônica com deduplicação por evento, isolamento por plataforma e evidência positiva de aceite.
- Testes automatizados de regras Firestore no Emulator Suite adicionados ao CI.
- Hook local `pre-push` e script comum de formatação, análise e testes.
- Ainda faltam migração de dados legados, backup/restore, exclusão completa, leitor Android, telas funcionais, integração Android e validação em aparelho.

## Executar
Na raiz do clone, instalar o hook:

```sh
bash fenix/tool/install-git-hooks.sh
```

O hook executa antes de cada push. Para rodar manualmente:

```sh
bash fenix/tool/verify.sh
```

Para testar regras Firestore localmente:

```sh
cd fenix
npm install
npx firebase-tools@13.29.2 emulators:exec --only firestore --project demo-controle-fenix "npm test"
```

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
