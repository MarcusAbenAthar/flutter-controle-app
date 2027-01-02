# Fênix — reescrita do Controle

A Fênix é a reescrita modular do Controle financeiro para motoristas. A branch de trabalho é `fênix`; a `main` não deve ser alterada por este trabalho sem autorização expressa.

## Arquitetura definida

- Flutter/Dart para domínio, aplicação e apresentação.
- Kotlin como arquitetura-alvo Android; o serviço Java legado permanece apenas como andaime temporário.
- Firebase Auth e Cloud Firestore como identidade e persistência oficial.
- Sem SQLite/Drift ou segunda base de negócio.
- Valores monetários em centavos inteiros; distâncias em metros.
- Dados de passageiro, telefone, placa e endereço completo não pertencem ao modelo persistido.
- Eventos nativos são lidos por fila durável; a fila só deve ser confirmada depois que os efeitos do evento forem persistidos.

## Estado verificado

A Fênix **não está pronta para produção**. O CI verde comprova compilação e testes automatizados, não captura real em Uber/99 nem paridade com o aplicativo legado.

Implementado no código:
- Núcleo de domínio financeiro, corridas, ciclo de vida, evidência de aceite e casamento por identidade explícita.
- Sessão Firebase/Auth, repositórios Firestore e metadados de sincronização.
- Telas iniciais de resumo, corridas, lançamentos, orçamento, relatórios, conta e modo dirigindo.
- Contrato Android/Dart e API de leitura/acknowledgement da fila nativa.
- Regras Firestore e testes no Emulator Suite.
- Parser inicial de ofertas Uber/99 com validação de identidade, preço, métricas, categoria e localidade. O parser ainda precisa ser integrado ao consumidor da fila e validado com fixtures reais sanitizadas.

Ainda pendente:
- Consumidor de fila de ponta a ponta: captura -> parser -> ciclo/aceite -> registro -> Firestore -> confirmação da fila.
- Correlação inequívoca entre a aparição do card e os eventos posteriores de aceite/andamento/encerramento.
- Paridade dos parsers e de todas as regras do legado, usando o catálogo de regressões.
- Migração de dados com backup verificado, reconciliação e relatório de divergências.
- Backup/restauração e exclusão integral de conta/dados.
- Substituição progressiva do monólito Android Java por módulos Kotlin testados.
- Matriz de funcionalidades completa, incluindo mapa/rotas, orçamento e exportação.
- Assinatura de produção, revisão de permissões/flavors e validação em aparelhos reais.
- Prova de rua: pelo menos 30 corridas em 3 dias, >=95% completas, zero duplicadas e zero PII persistida.

Consulte `docs/MIGRATION_PLAN.md`, `docs/REGRESSION_CATALOG.md` e `ARCHITECTURE.md` para os gates de conclusão. Não marcar uma etapa como pronta apenas por estar escrita, analisada ou compilada.

## Executar

Dentro de `fenix/`:

```sh
flutter pub get
dart format --output=none --set-exit-if-changed lib test
flutter analyze --fatal-infos --fatal-warnings
flutter test --reporter expanded
```

Testes das regras Firestore:

```sh
npm install
npx firebase-tools@13.29.2 emulators:exec --only firestore --project demo-controle-fenix "npm test"
```

O CI executa formatação, análise, testes Dart/nativos, builds por flavor e testes das regras. A aprovação de CI não substitui testes em aparelhos reais.
