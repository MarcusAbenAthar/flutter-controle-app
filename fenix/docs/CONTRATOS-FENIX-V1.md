# Fênix — especificação de contratos (v1)

Status: especificação de referência para a implementação atual. Um contrato documentado não prova que a integração nativa esteja concluída.

## 1. Princípios e invariantes

- Dinheiro é representado em centavos inteiros; distância em metros inteiros; duração em segundos inteiros; timestamps em UTC epoch milliseconds.
- Nenhum campo ausente é inferido. Nenhum valor conflitante é escolhido por prioridade arbitrária.
- Oferta observada não significa corrida aceita.
- Uma captura e uma aparição visual são identidades diferentes.
- Conteúdo bruto de OCR/árvore é transitório. Persistir somente campos permitidos e sanitizados.
- Persistência idempotente precede ACK da fila nativa.
- Erro, falta de evidência ou ambiguidade nunca se convertem em dado financeiro confirmado.

## 2. Contratos por módulo

### Domain

**Responsabilidade:** tipos imutáveis e regras puras de negócio; não acessa Flutter, Android, Firebase ou rede.

**Entradas:** valores tipados (Money em centavos, distâncias em metros, timestamps UTC ms, plataforma/tipo/estado explícitos).

**Saídas:** decisões determinísticas e snapshots imutáveis.

**Erros/ambiguidade:** rejeitar valores fora dos limites/invariantes; representar ausência como null e ambiguidade como estado/razão explícita; não corrigir nem arredondar silenciosamente.

**Aceitação verificável:** testes unitários para limites, arredondamento, transições permitidas/proibidas, evidência positiva de aceite, identidade e idempotência.

### Platform — NativeReaderEvent / NativeReaderGateway

**Responsabilidade:** validar envelope recebido do Android e expor leitura/ACK da fila pelo MethodChannel `br.com.marcusaben.controle/leitura_corrida`.

**Entradas:** JSON da fila contendo id, timestamp, package, linhas de texto e metadados de identidade/origem/fase.

**Saídas:** eventos tipados e imutáveis; `peek()` devolve eventos; `confirmProcessed(ids)` confirma IDs estáveis.

**Erros/ambiguidade:** payload ausente/malformado, campos acima dos limites, tipo incorreto ou falha de canal lançam erro; identidade ausente/inválida não deve ser inventada. Fases que não sejam oferta não são descartadas pelo leitor de cards.

**Aceitação verificável:** testes de codec/limites; testes de canal para payload vazio, JSON inválido, fila vazia, IDs inválidos e falha de ACK; compatibilidade documentada com o produtor Android.

### Platform — PlatformRideOfferParser

**Responsabilidade:** converter linhas transitórias de uma aparição em OfferSnapshot; sem persistência e sem efeitos colaterais.

**Entradas:** NativeReaderEvent com fase, pacote, captureId, appearanceId, tipo de oferta e linhas.

**Saídas:** OfferParseResult com status, snapshot opcional e lista de issues estáveis.

**Erros/ambiguidade:** fase não-oferta, plataforma não suportada, identidade ausente/inválida; tarifa ausente, múltipla, inválida ou fora de R$ 3,00–R$ 600,00; mais de duas durações/distâncias; categorias conflitantes. Categoria conflitante resulta em null + `category_ambiguous`; não combinar palavras de linhas distintas para afirmar Comfort Exclusivo. Não interpretar R$/km, R$/min ou km/h como tarifa/trecho.

**Aceitação verificável:** testes unitários para cada issue; três fixtures da base sanitizada; categoria conflitante nunca afirmada; tarifa, métricas e localidades sem falsos positivos.

### Application — OfferReadEngine

**Responsabilidade:** acumular leituras parciais de árvore/OCR da mesma aparição e impedir sobrescrita de conflito.

**Entradas:** eventos da mesma aparição, com IDs de captura/aparição e timestamps consistentes.

**Saídas:** OfferReadResult: ready, incomplete, ambiguous, updated, duplicate, conflictingAppearance, expiredIncomplete ou estados de descarte tipados.

**Erros/ambiguidade:** identidade/plataforma/timestamp divergentes ou campos previamente preenchidos com valores diferentes envenenam a aparição como conflito; leitura parcial pode ser completada; leitura ambígua não pode apagar um valor anterior nem ser promovida a pronta.

**Aceitação verificável:** testes de complemento de campos, duplicata, conflito por campo, expiração e isolamento por appearanceId; conflito permanece não elegível para aceite.

### Application — NativeOfferQueueProcessor

**Responsabilidade:** consumir eventos de oferta, agrupar IDs por aparição, persistir resultado sanitizado e só então confirmar eventos.

**Entradas:** NativeReaderQueuePort, callback PersistOfferRead, instante UTC e eventos da fila.

**Saídas:** relatório com contagens, IDs confirmados, conflitos, expirados, adiados e eventos não tratados.

**Erros/ambiguidade:** falha de peek interrompe o ciclo; falha de persistência impede ACK; falha de ACK permite retry com a mesma chave idempotente; leituras incompletas permanecem na fila até completar ou expirar; fases de ciclo são deixadas ao processador de ciclo.

**Aceitação verificável:** testes de ordem persist-before-ACK, persistência idempotente, retry após falha de ACK, adiamento/expiração e preservação de eventos de ciclo.

### Domain — AcceptancePolicy / Application — RideAcceptanceProcessor

**Responsabilidade:** confirmar aceite somente com evidência positiva da plataforma, plataforma/aparição correspondentes e janela temporal válida; aplicar eventos ao ciclo de corrida.

**Entradas:** snapshot da oferta, plataforma, tipo de evento, evidência, timestamp e ciclo-alvo.

**Saídas:** decisão tipada e resultado de processamento com estado/razão.

**Erros/ambiguidade:** botão pressionado, toast isolado ou desaparecimento do card não provam aceite; plataforma/aparição divergentes, oferta expirada, identidade inválida, extração ambígua ou prova exclusiva ausente são rejeitados; evento retroativo exige política própria.

**Aceitação verificável:** matriz de testes por evidência, plataforma, janela temporal, estado do ciclo, evento retroativo e oferta agendada; nenhuma transição confirmada sem evidência positiva.

### Domain — OfferAppearanceDeduplicator

**Responsabilidade:** deduplicar por appearanceId, não por fingerprint do conteúdo do card.

**Entradas:** OfferSnapshot com captureId e appearanceId.

**Saídas:** registered, duplicate ou invalid.

**Erros/ambiguidade:** IDs vazios/inválidos não são registrados; aparições diferentes do mesmo conteúdo permanecem distintas.

**Aceitação verificável:** testes de repetição do mesmo ID, mesmo conteúdo com ID diferente e identidade inválida. A implementação atual mantém Set em memória; persistência/retenção durável ainda depende da camada de armazenamento.

### Data

**Responsabilidade:** codecs/repositórios Firestore; sem regra financeira ou OCR.

**Entradas:** objetos de domínio sanitizados e UID autenticado capturado no início da operação.

**Saídas:** gravação/consulta por UID, com IDs idempotentes e estado de sincronização distinguindo fila local do servidor confirmado.

**Erros/ambiguidade:** sem UID não lê/grava; troca de conta invalida novas operações da sessão anterior; falha de rede não é sucesso remoto; operações multi-documento atômicas usam batch/transaction conforme suporte online.

**Aceitação verificável:** testes de repositório e regras Firestore no Emulator Suite, isolamento entre UIDs, retries com IDs estáveis, estados offline/pendente e reconciliação.

### Presentation

**Responsabilidade:** renderizar estado, configuração e feedback; não calcula dinheiro nem promove dados incompletos a confirmados.

**Entradas:** estado de aplicação/domínio e comandos do usuário.

**Saídas:** projeções visuais e comandos tipados.

**Erros/ambiguidade:** mostrar Conferir/pendente/erro sem somar ao bruto confirmado; indisponibilidade de autenticação/sincronização deve ser explícita.

**Aceitação verificável:** testes de widget para estados carregando, vazio, erro, offline/pendente, Conferir e confirmado; nenhum cálculo financeiro duplicado na UI.

### Android nativo — adaptador, fila, OCR e notificações

**Responsabilidade-alvo:** captura de eventos e texto, fila durável, OCR local, lifecycle e notificação; serviço de acessibilidade deve ser adaptador fino.

**Entradas:** callbacks do Android, árvore de acessibilidade e imagem transitória.

**Saídas:** envelope versionado e sanitizado no canal Flutter; texto bruto/imagem não persistem nem são enviados para analytics.

**Erros/ambiguidade:** permissão revogada, app alvo indisponível, captura/OCR falha, fila cheia, evento inválido ou conflito de OCR são estados explícitos; não ACK antes da persistência de consequência.

**Aceitação verificável:** testes JVM para regras puras, testes de contrato do canal, testes instrumentados e validação em aparelho real; ML Kit deve ser comprovado com imagens reais sanitizadas e saída OCR registrada em ambiente de teste sem PII.

## 3. Dependências e estado comprovado no código inspecionado

- Flutter/Dart SDK declarado: `>=3.10.0 <4.0.0`; workflow fixa Flutter `3.50.4`.
- Dependências Dart declaradas: Riverpod, Material UI, GoRouter, Firebase Core/Auth/Firestore, intl e uuid; Flutter Test e flutter_lints em desenvolvimento.
- Android declara ML Kit Text Recognition `16.0.1`, Firebase Auth/Firestore, AndroidX Car App e Credentials; Java/Kotlin target 17.
- A árvore Android inspecionada anteriormente contém legado Java e um serviço de acessibilidade monolítico. A dependência ML Kit e a presença de código OCR não comprovam leitura real das imagens.
- A própria ferramenta `evaluate_reader_photos.dart` documenta que usa transcrições manuais; avalia o parser, não ML Kit OCR.
- O processador de fila usa callback de persistência; a durabilidade real depende da implementação concreta injetada e da integração Android.
- O deduplicador apresentado é em memória; não equivale a deduplicação durável após reinício.

## 4. Limitações e lacunas abertas

1. Não há evidência nesta especificação de execução OCR ML Kit nas três imagens reais.
2. Não há evidência de validação em aparelho Android físico.
3. A presença do monólito Java impede declarar concluída a migração modular Kotlin.
4. O contrato de persistência é uma interface/callback; é necessário verificar a implementação concreta e a sua semântica de durabilidade.
5. A fila nativa e o ciclo de vida Android precisam de testes de contrato/instrumentação e prova de recuperação após encerramento do processo.
6. CI verde prova somente as etapas executadas pelo workflow naquele SHA; não substitui validação visual/OCR/aparelho nem prova produção.
7. Os contratos de Data/Presentation/Android acima são contratos-alvo derivados da arquitetura declarada; só devem ser marcados implementados após rastrear cada implementação concreta e teste correspondente.

## 5. Critérios globais para declarar pronto

- CI obrigatório verde no SHA exato, sem jobs/etapas ignorados que sejam obrigatórios.
- Testes unitários Dart e Android, regras Firestore no Emulator Suite e builds debug dos dois flavors.
- 3/3 fotos sanitizadas aprovadas pelo parser e avaliação; OCR ML Kit separado e comprovado nas imagens.
- Testes de canal e fila durável demonstram persist-before-ACK, retry idempotente e recuperação após morte do processo.
- Validação em aparelho real com Uber e 99, sem dados pessoais persistidos, sem duplicações e sem bloqueio de interação.
- Critérios operacionais definidos pelo produto medidos em amostra real antes de uso financeiro.
