# Histórico de feedback — caixa central (sanitizado)

Resumo técnico de todos os feedbacks conhecidos da caixa central, para
comparar feedback × motor ([README.md](README.md) tem a tabela
versão→motor). **Repositório público: aqui não entra nome, e-mail, endereço
completo, imagem, pacote bruto nem segredo** — só relato resumido, causa e
status. Onde o registro não existe, está marcado "não registrado"; nada é
inventado.

| id | Data | Versão / motor | Aparelho | Relato resumido | Causa provada / hipótese | Status |
|---|---|---|---|---|---|---|
| 1 | 28/12/2026 | v80 (1.74.0) / V1 | não registrado | Feedback de teste, relato vazio | Provou a recepção da caixa central; expôs falta de aviso de chegada | Fechado (vigia criada depois) |
| 2 | 28/12/2026 17:32 | v81–v82 / V1 | não registrado | Card Uber sem valor capturado | Provado no pacote: valor na árvore 0, OCR Uber quase não disparava (throttle/teto consumidos, captura preta) contra centenas de disparos no total | Corrigido na v82 (portões pré-OCR, rechecagem por pacote, segunda foto) |
| 3 | 28/12/2026 | não registrado / V1 | não registrado | Contadores do card Uber lidos para comparação | Não registrado | Não registrado |
| 4 | 28/12/2026 | v81 (1.75.0) / V1 | aparelho de testador | Acessibilidade habilitada, mas app mostra análise em tempo real desativada | Ligado ≠ conectado no aparelho | Entrou no pacote da v83 (separar ligado/conectado, guiar religamento) |
| 5 | 30/12/2026 | v89–v90 / V1 | não registrado | Total do card × parcela; tempo final; reajuste | Total rotulado deve vencer parcela; excesso de km/tempo provado contra o card confirma reajuste, seção forte sozinha não | Corrigido na v90 |
| 6 | — | — | — | Não registrado | — | — |
| 7 | — | — | — | Não registrado | — | — |
| 8 | — | — | — | Não registrado | — | — |
| 9 | — | — | — | Não registrado | — | — |
| 10 | 30/12/2026 19:08 | v90 (1.84.0) / V1 | Xiaomi Android 15 | Relato vazio; motor falhando na rua no dia da publicação | Análise achou 13 furos; central: testes com cenário já classificado, sem parser/OCR reais; identidade se perde captura→aceite | Virou a v91 (fusão de frentes auditadas) |
| 11 | 30/12/2026 20:05 | v90 (1.84.0) / V1 | Xiaomi Android 15 | Relato vazio | Mesmo quadro do id 10; dois envios em 13 s levantam hipótese de confirmação de envio pouco clara (não provada) | Idem id 10 |
| 12 | 30/12/2026 20:05 | v90 (1.84.0) / V1 | Xiaomi Android 15 | Relato vazio | Idem id 11 | Idem id 10 |
| 13 | 31/12/2026 12:34 | v91 (1.85.0) / V1 | Xiaomi Android 15 | "Card lido errado": corrida aceita sem valor detectado, km de embarque no lugar do total, registro fragmentado | Provado com pacote aberto: OCR não rodava na janela do card (25/26 ciclos `ocr=0`), árvore tinha valor/km não extraídos, fragmento×card sem identidade, imagem guardada era de outra corrida | Correção na v92; causa de fundo virou o desenho do V2 |
| 14 | 31/12/2026 12:37 | v91 (1.85.0) / V1 | moto g52, Android 13 | Última corrida sempre voltando para confirmação, repetidas vezes | Pacote sem foto e sem evento da volta; 3 fechadas com "reajuste a confirmar" — leitura provável: reajuste pendente pedindo confirmação | Tratado no V2 (confirmada é estado final) |
| 15 | 31/12/2026 13:43 | v91 (1.85.0) / V1 | moto g52, Android 13 | App interpretando que está em corrida e recusando comando de atualizar | Sequência provada: encerramento forte → evento/OCR → relato; resíduo de estado após encerramento (inferência, sem campo técnico no pacote). Foto mostrou card com valor em ponto decimal (`R$ 8.63`) | Corrigido na v93 (atualizar nunca bloqueado por estado preso) |
| 16 | 31/12/2026 15:38 | v93 (1.87.0) / **V2** | Xiaomi Android 15 | Relato vazio; motor novo falhou também no primeiro dia | Pacote aberto e foto vista: bônus de missão capturado como valor (indício forte), rastreabilidade captureId majoritariamente ausente, card 99 fotografado sem pouso visível | Aberto; evidência de entrada do V3 |
| 17 | 31/12/2026 16:43 | v93 (1.87.0) / **V2** | Xiaomi Android 15 | Relato vazio; segundo pacote do dia no motor novo | Pacote aberto, **sem imagem** (nenhuma captura OCR ≤30 min): inversão captureId (transições e corridas em ids diferentes), contadores de versões antigas negativos, bônus de missão R$ 28,00 repetido, fechadas com viagem 0 km, throttle como maior falha | Aberto; evidência de entrada do V3 |
| 18 | 31/12/2026 23:12 | v93 (1.87.0) / **V2** | Xiaomi Android 15 | Relato vazio; feedback de fim de dia, print Conferir 6/Feitas 13 e vídeos do histórico Uber/99 | Pacote aberto (2.383 linhas), **sem imagem de novo** (nenhuma ≤30 min): aceites do ciclo **−67**, 18 captureIds com 0 transições/0 corridas e 33 corridas sem captureId, pendente mesmo com valor presente, duplicado R$ 31,99/13,2 km ×2; contra a rua, fragmentação da noite provada (20:33, 20:03, 19:40) | Aberto; evidência de entrada do V3 |

## Lacunas declaradas

- Ids 6–9: nenhum registro encontrado nas fontes consultadas (memória do
  projeto, manual, checklist). Se existirem na caixa central, nunca foram
  triados/registrados — marcar como lacuna, não preencher de memória.
- Id 3: só consta a leitura dos contadores; relato, versão e desfecho não
  registrados.
- Pacotes completos foram abertos nos ids 13, 14 (sem imagem), 15, 16, 17
  (sem imagem) e 18 (sem imagem). Nos demais, a evidência é o
  relato/contadores da época.
- Feedback de fim de dia de 31/12/2026 chegou: é o id 18, documentado
  abaixo com pacote aberto e reconciliação contra a verdade de rua.

---

# Detalhe por versão (análise do Piloto junto de cada feedback)

Convenção: **provado** = pacote/print aberto ou reprodução executada;
**hipótese** = leitura sem prova fechada. "Prova visual" diz se imagem/print
foi aberto. Contadores são os do pacote/diagnóstico da época, sanitizados.

## v80 (1.74.0) — Motor V1

### id 1 — 28/12/2026, relato vazio
- Prova visual: pacote lido somente-leitura; sem imagem relatada.
- Contadores: pacote com 15.221 eventos de oferta/falhas desde a v80
  (incluindo ENT 55).
- Análise: recepção da caixa central provada; defeito era de processo —
  ninguém era avisado da chegada. Causa provada, não hipótese.
- Alteração gerada: vigia de feedback (aviso a cada 30 min, só leitura,
  sem pacote na view). Status: **fechado**.

## v81 (1.75.0) — Motor V1

### id 2 — 28/12/2026 17:32, card Uber sem valor
- Prova visual: pacote aberto e lido (contadores).
- Contadores: valor na árvore 0; OCR Uber disparou 1× (captura-preta)
  contra 127 disparos/93 com valor no total; ENT Uber
  throttle-sem-sinal-forte 112, teto-coletas 34, arvore-vazia 18.
- Análise: a camada pré-OCR estrangulava a Uber — teto/throttle consumidos
  (inclusive pela 99) e farejo genérico não furava o throttle. Provado
  pelos contadores, não hipótese.
- Alteração gerada: v82 — teto e rechecagem por pacote (99 não consome a
  vaga da Uber), farejo "aceitar…" genérico e valor+categoria furam
  throttle, arvore-vazia de evento real recheca em 450 ms sem loop,
  captura-preta ganha segunda foto em 700 ms, `maiorValor` nativo alinhado
  ao parser Dart. Status: **fechado na v82** (o sintoma volta por outra
  causa no id 13).

### id 4 — 28/12/2026, acessibilidade ligada mas análise "desativada"
- Prova visual: relato de testador; sem pacote detalhado registrado.
- Análise: ligado ≠ conectado no aparelho. Hipótese forte, sem contadores
  registrados.
- Alteração gerada: pacote v83 — separar ligado/conectado e guiar o
  religamento (popup uma vez por abertura, linguagem de motorista, um
  toque abre o lugar certo no Android). Status: **fechado na v83/v84**;
  prova final é o aparelho do testador.

### id 3 — 28/12/2026
- Só consta leitura dos contadores do card Uber para comparação. Relato,
  versão, contadores e desfecho **não registrados**. Status: lacuna.

## v84 (1.78.0) — Motor V1, versão quebrada (sem feedback id)

- Publicada e quebrada nos aparelhos: serviço de acessibilidade não
  existia no APK (fontes Java ignoradas na build; APK sem leitor e sem
  tela principal). A conferência tinha olhado assinatura e tamanho, não o
  conteúdo. Rollback do ponteiro para a v82.
- Alteração gerada: regra permanente — conferir o conteúdo do APK por
  dentro antes de publicar (classes do leitor e tela principal no dex,
  package, versionCode/Name, assinatura). Status: **fechado como processo**;
  v85 republicou com o leitor dentro, conferido.

## v89–v90 (1.83.0–1.84.0) — Motor V1

### id 5 — 30/12/2026, total × parcela e reajuste
- Análise: no card e na seção final, total rotulado vence parcela; tempo
  final em formato `20min40s` precisava ser lido; reajuste confirma com
  excesso de km/tempo provado contra o card, seção forte sozinha não
  confirma. Regra de dinheiro, provada por caso real.
- Alteração gerada: v90 (commits de total rotulado e tempo final).
  Status: **fechado na v90**.

### ids 10, 11, 12 — 30/12/2026 19:08 e 20:05 (×2), relatos vazios, v90
- Prova visual: pacotes **não abertos** na época (exigiam painel); análise
  foi sobre o código e o comportamento relatado na rua.
- Análise (13 furos): central é que os testes montavam cenário já
  classificado, sem parser/OCR reais — casamento retroativo por
  proximidade sem piso/margem, "exclusiva" decidida por ausência, mesmo
  card relido após 60 s virando dois candidatos. Identidade se perdia entre
  captura, classificação, fila e aceite. Dois envios em 13 s: hipótese de
  confirmação de envio pouco clara, **não provada**.
- Contexto do mesmo dia (relato de testador, sem id): divergência inversa
  — registros a mais e valor absurdo de corrida curta, mecanismo provado
  depois: total do dia entrando como valor de corrida.
- Alteração gerada: v91 — fusão de duas frentes auditadas (integridade de
  casamento + captura/aceite Uber), exclusiva por conjunção
  selo+CTA+valor+tempo/km, andamento sem identidade não confirma dinheiro,
  plausibilidade valor×km/tempo em toda fonte. Status: **fechado na v91**
  quanto a esses furos; o sintoma de valor perdido voltou por outra causa
  no id 13.

## v91 (1.85.0) — Motor V1

### id 13 — 31/12/2026 12:34, "card lido errado"
- Prova visual: **pacote aberto e imagem decodificada e vista**
  (194.896 caracteres, 1.538 linhas).
- Caso: corrida Uber Comfort real R$ 36,18, 21,12 km, 24m56. App gravou
  dois registros R$ 0: fragmento 11:52 (4,1 km/11 min, só embarque) e
  principal 11:55 (21,3 km/25 min, aguardando valor).
- Contadores: eventos 11:51–11:55 = 26× `ENT sem-valor-na-janela`, 25 com
  `ocr=0`; teto=0, throttle=0. Cobertura da janela: OCR 36, acessibilidade
  7, sem coleta 27 de 70. Árvore tinha os nós `R$36,18` (sem espaço) e
  `21.12 km` (ponto decimal); viagem gravada 0,0 km.
- Imagem do pacote: **não era essa corrida** — outro card Uber (R$ 13,90,
  dinâmico 1,7x, R$/km exibido, taxa de espera inclusa, embarque
  2 min/648 m, viagem 13 min/6,6 km). Três valores em dinheiro no mesmo
  card. Identidade imagem×corrida quebrada, provado no print.
- Print de diagnóstico do mesmo dia (13:09): 1.659 eventos (Uber 1.530,
  99 129), fases aceita 123/andamento 136/encerrada 22/espera 3/oferta 14/
  sem-fase 196; **valor capturado do card = 0**, valor lido da tela = 0;
  cards vistos 5 (exclusiva 0, radar 0, lista 99 2); OCR disparado 6, com
  valor 5, sem captura 12, último destino
  `ocr-sem-discriminador-descartado`; 36 corridas automáticas, 3
  aguardando valor.
- Causas provadas: (1) ausência de coleta — OCR não rodava na janela do
  card, não foi descarte por limite; (2) formatos reais não extraídos da
  árvore; (3) fragmentação aceite-antes-do-card × card sem valor, sem
  identidade para fundir; (4) imagem solta sem amarra; (5) observabilidade
  insuficiente (sem captureId/ciclos/pousos no pacote).
- Alteração gerada: v92 (fusão fragmento×card com guardas, OCR tardio pelo
  captureId completa sem duplicar, regressões T13-1..5 em entrada bruta) e,
  pela causa de fundo, o desenho inteiro do **V2**. Status: **fechado na
  v92/V2** quanto ao caso; prova de rua do conserto segue aberta.

### id 14 — 31/12/2026 12:37, moto g52 Android 13, "voltando para confirmação"
- Prova visual: pacote aberto; **sem imagem nenhuma** (coleta não era
  obrigatória — defeito de processo que o V2 corrige).
- Contadores: 344 linhas de falha agregadas; 10 corridas automáticas
  recentes todas fechadas, 3 com "reajuste a confirmar", nenhuma
  pendente-valor; último evento contabilizado ~1 h antes do relato;
  nenhum campo/evento de "voltando para confirmação" no pacote.
- Análise: hipótese mais provável — reajuste pendente pedindo confirmação
  repetidas vezes, não corrida confirmada ressuscitando. **Hipótese, não
  provado** (pacote não mostra a volta).
- Alteração gerada: V2 — confirmada é estado final; reajuste com excesso
  provado ainda corrige. Status: **tratado no V2, prova de rua aberta**.

### id 15 — 31/12/2026 13:43, moto g52 Android 13, "em corrida" recusando atualizar
- Prova visual: **pacote aberto e imagem decodificada e vista** — tela de
  feedback sobre card Uber Comfort Exclusivo de `R$ 8.63` (ponto decimal),
  com "Est. de R$2,78/km" e "+15% de ganhos Uber Pro" no mesmo card;
  embarque 3 min/0,7 km, viagem 6 min/2,4 km.
- Sequência provada: encerramento forte 13:40:06 → evento Uber 13:42:19 →
  OCR com valor 13:42:23 → pacote 13:43:12 → relato 13:43:14. Nenhum campo
  técnico "em corrida"/"atualizar" no pacote; depurador desligado, sem dump.
- Análise: resíduo de estado após encerramento recusando o comando de
  atualizar — inferência sustentada pela sequência, sem campo que a prove.
  Bônus da foto: formato `R$ 8.63` verificado no código do V2 — aceito nos
  dois caminhos (árvore e OCR), e o R$/km estimado não vira valor
  principal (sufixo /km exclui o candidato); falta teste de regressão com
  o formato exato, listado para a próxima versão.
- Alteração gerada: v93 — comando manual de atualizar nunca bloqueado por
  estado "em corrida" preso/falso; só a notificação automática espera a
  corrida fechar. Regressão própria. Status: **fechado na v93** (testador
  confirmou atualização depois).

## v93 (1.87.0) — Motor V2

### id 16 — 31/12/2026 15:38, relato vazio, motor novo falhou
- Prova visual: **pacote aberto e foto vista pelo Piloto** (imagem não
  reproduzida aqui — repo público, sem endereço/nome).
- Contadores do pacote: cards vistos 32, OCR disparado 32, OCR com valor
  16 (50%), sem captura 46, dumps 365, depurador 359/900.
- **Rastreabilidade quebrada**: 9 captureIds, todos com transicoes=0 e
  corridas=1; 33 registros sem captureId. A rastreabilidade
  disparo→foto→OCR→pouso está majoritariamente ausente e o pacote não
  discrimina as 4 etapas por captureId — a identidade prometida pelo V2
  não chegou ao pacote de forma auditável.
- Corridas recentes no pacote: 15:38 R$ 25,09/15,7 km fechada (captura
  15:37:44); 15:24 pendente sem valor e sem km de viagem (embarque
  1,1 km); 15:18 R$ 28,00/0,9 km fechada; 15:06 R$ 28,00/4,5 km fechada;
  14:55 pendente R$ 6,70/2,0 km. Descarte por dedupe às 15:38:04, após o
  pouso.
- **Divergência principal (indício forte, marcado como tal)**: dois
  registros de R$ 28,00 idênticos com km muito diferentes (0,9 e 4,5) e
  destino contaminado por texto de missão ("Parabéns! Você ganhou
  R$ 28/…") — bônus de missão capturado como valor/destino, não tarifa da
  corrida. Pendentes incompletos (sem valor/km) também presentes.
- Foto (última imagem OCR do pacote): card 99 de R$ 19,10, dinâmico 1,5x,
  R$ 1,80/km, tarifa base dinâmica R$ 3,46 inclusa, taxa de parada
  R$ 0,70 inclusa, embarque 9 min/2,7 km, 1 parada, viagem 19 min/7,9 km.
  **Esse valor não aparece nas corridas recentes do pacote** — card
  fotografado sem pouso correspondente visível (aceite/recusa
  desconhecidos, não presumir). Três valores monetários nomeados no mesmo
  card 99 provam de novo: âncora no valor principal é obrigatória; base,
  parada e R$/km nunca são candidatos.
- Contexto: primeiro dia de rua do V2; desenho considerado ok pelo Marcus;
  hipótese dele registrada: detecção do card 99 funcionava no V1 e pode ter
  piorado no olho novo — transplantar a detecção antiga é pauta do V3.
- Alteração gerada: nenhuma ainda; evidência de entrada do V3 (ver
  [MOTOR-V3.md](MOTOR-V3.md)) junto do feedback de fim de dia.
  Status: **aberto**.

### id 17 — 31/12/2026 16:43, relato vazio, segundo pacote V2 do dia
- Prova visual: **pacote aberto; sem imagem** — pacote de 140.083
  caracteres / 1.997 linhas, última linha declara nenhuma imagem OCR nos
  últimos 30 min. Sem foto, a análise é só de contadores/registros; nada
  de causa visual presumida.
- Contadores globais do pacote: eventos 3.272 (Uber 3.115, 99 157),
  dumps 118; fases aceita 250, andamento 132, encerrada 86, espera 31,
  oferta 39, sem-fase 255; valor capturado do card 1, valor lido da tela
  0; cards vistos 18, lista 99 4, agendada 1; valor na árvore 4, OCR
  disparado 23, OCR com valor 7, sem captura 18.
- Recorte só v93: eventos 24, ofertas 7, aceites 5, encerradas 5, valor
  do card 3, cards 20. Ou seja, o global mistura versões — e as versões
  antigas aparecem com contadores **negativos** (v92 com −1.040): contador
  sem escopo de versão não fecha conta e não serve de prova.
- **Inversão captureId**: 37 captureIds, 41 transições, 9 corridas; os 9
  ids com corrida têm 0 transições e 28 ids sem corrida concentram as 41
  transições. 33 registros sem captureId; lista total 42, só 9 com
  corrida. Transição e pouso moram em identidades diferentes — a amarra
  disparo→foto→OCR→pouso continua quebrada, agora com sinal invertido em
  relação ao id 16.
- Fechadas recentes: R$ 16,21/3,5 km (99); **R$ 28,00 sem km ×2** (mesmo
  padrão de bônus de missão do id 16); R$ 19,11/9,4 km; R$ 22,08/8,5 km;
  R$ 10,80 com viagem 0 km; R$ 10,41 com viagem 0 km (99); R$ 16,21
  duplicado/4,5 km (mesmo valor do primeiro, km diferente);
  R$ 12,19/3,2 km. Viagem 0 km fechando com valor cheio e mesmo valor
  com km diferente são divergências nomeadas, não fechamento normal.
- Falhas agregadas: 290 = 214 + 76; por app Uber 262, 99 28; motivos:
  throttle 90 (maior), janela 19, captura-falhou 12, tipo 9, delta 6,
  descartados 7. Throttle comendo card é o maior motivo nomeado.
- Alteração gerada: nenhuma ainda; evidência de entrada do V3 (ver
  [MOTOR-V3.md](MOTOR-V3.md)). Status: **aberto**.

### id 18 — 31/12/2026 23:12, relato vazio, feedback de fim de dia
- Prova visual: **pacote aberto; sem imagem de novo** — 2.383 linhas,
  nenhuma imagem recente (≤30 min) para enviar. É a segunda vez seguida
  (ids 17 e 18) que a janela de 30 min perde a prova visual do fim do
  dia; mecanismo já documentado no id 17
  (`CorridaAccessibilityService.java:569-573`, `:2035`, `:6014-6113`;
  `lib/services/feedback_central.dart:101-118`). Print do app às 23:11
  (Conferir 6, Feitas 13) e vídeos do histórico Uber/99 são a prova
  visual externa — reconciliação completa na seção própria abaixo.
- Contadores globais do pacote: eventos 17.354, dumps 521; fases oferta
  430, fraca 1.945, sem-fase 2.538; valor capturado do card **1** — um
  dia inteiro de rua (19 corridas reais) e o contador de valor de card
  continua em 1. OCR disparado 120, OCR com valor 60, **sem captura
  162**: sem captura > disparado > com valor, funil em unidades que não
  fecham (mecanismo no id 17: incrementos em pontos distintos,
  `CorridaAccessibilityService.java:3840`, `:4894`, `:5106`, `:6045`).
  Último destino: `ocr-conferir-sem-discriminador` — OCR achou valor e
  o motor descartou por falta de discriminador, o mesmo destino do
  diagnóstico do id 13.
- Ciclo de leitura: ofertas 396, **aceites −67**, encerradas 10, cards
  148. Aceite negativo é contador sem escopo de versão/subtração sem
  trava, já provado no id 17 (`CorridaAccessibilityService.java:512-550`,
  `:315-364`; `lib/services/leitura_servico.dart:1129-1138`): o número
  não descreve a rua, descreve a contabilidade quebrada.
- **captureId zerado:** 18 captureIds, **todos com 0 transições e 0
  corridas**; 33 corridas recentes sem captureId. No id 16 eram 9 ids
  com corrida e 33 sem; no id 17, inversão; no id 18, nenhum id carrega
  transição nem pouso. A identidade prometida pelo V2 não aparece em
  nenhum registro do fim do dia (mecanismo: id nasce só na oferta
  `CorridaAccessibilityService.java:1992-1999`, aceite sem id
  `:2083-2092`, id inventado por evento `leitura_filas.dart:1933-1935`).
- Recentes em Conferir no pacote: 23:12 R$ 9,99/3,1 km pendente; 21:30
  R$ 32,80/13,2 km pendente + reajuste; **21:17 R$ 31,99/13,2 km pendente
  ×2, duplicado com captures diferentes**; 21:02 R$ 11,59 reajuste;
  20:38 R$ 24,98 pendente + reajuste; 19:44 R$ 11,20 reajuste.
  Divergências nomeadas: **pendente mesmo com valor e km presentes**
  (valor existe e mesmo assim não fecha — nascimento/fecho de pendente
  já documentado, `leitura_filas.dart:4118-4136`, `:4508-4513`) e
  duplicidade mesmo valor/km com identidade diferente (tombstone/aceite
  sem kmDestino, `leitura_filas.dart:183-187`, `:1102-1104`,
  `:132-149`/`:527-534`).
- Noite 19:40–20:36 no log de falhas: 16 registros entre 19:48 e 20:26
  (siglas CAS/ENT/CLS) **sem valor nem km** — o log da janela em que a
  rua fragmentou (19:40, 20:03, 20:33) não carrega o dado que
  explicaria o mecanismo; a fragmentação está provada no resultado
  contra a rua (seção abaixo), o mecanismo por fragmento continua
  hipótese amarrada aos buracos já citados.
- Alteração gerada: nenhuma ainda; evidência de entrada do V3 (ver
  [MOTOR-V3.md](MOTOR-V3.md)). Status: **aberto**.

## Análise completa com prova no código (31/12/2026)

Auditoria de leitura do código v93 (main de código `606e3d0`), defeito por
defeito: prova do pacote/foto × arquivo:linha que causa ou permite × causa
provada ou hipótese. Caminhos relativos à raiz do repo; nativo =
`android/app/src/main/kotlin/br/com/marcusaben/controle/`.

### id 13 (v91/V1) — card lido errado, valor zerado

- **Prova:** print R$36,18/21,12 km; registro R$0,00. Pacote: 26 eventos
  sem valor na janela, 25 com `ocr=0`; árvore tinha `R$36,18` (sem espaço)
  e `21.12 km` (ponto) não extraídos; foto do pacote era de outra corrida
  (R$13,90) — imagem sem identidade.
- **Formatos — corrigido no V2:** `lib/services/leitura_parser.dart:877-879`
  aceita `R$36,18` (`\s*`) e ponto decimal (`\d+\.\d{2}`);
  `leitura_parser.dart:1126` aceita `21.12 km`; nativo espelha em
  `CorridaAccessibilityService.java:955-958` e `:963-964`. Regressão
  escrita em `test/motor_novo_dart_test.dart:70-88` (prova é CI/rua).
- **OCR não disparar — parcial:** gate atual em
  `CorridaAccessibilityService.java:1932-1986` (promoção a oferta) e
  `:5025-5121` (disparo com recaptura). **Buraco provado por leitura:**
  Dart destravou card com dinâmico (`leitura_parser.dart:380-398`), o
  nativo não: `CorridaAccessibilityService.java:936-949` mantém
  "pico de ganhos/preco dinamico" em tela ignorada e `:3482` retorna
  ignorada antes do teste de oferta `:3518-3558`; promoção só aceita
  sem-fase/andamento-fraco (`:1940-1947`). Card Uber dinâmico + Aceitar
  pode morrer sem OCR — mesma assinatura do id 13.
- **Fragmento aceite-sem-card — corrigido:** fusão em
  `lib/services/leitura_filas.dart:3655-3716`.
- **Hipótese × falta:** repartir os 25 `ocr=0` entre dispensa legítima
  (`valor-na-arvore`, `CorridaAccessibilityService.java:2042-2045`),
  ignorada por dinâmico e throttle exige o log do pacote linha a linha.

### id 14 (v91/V1) — última corrida voltando para confirmação

- **Prova:** relato repetido; pacote sem foto, 3 reajustes a confirmar,
  nenhum evento literal de "voltando".
- **Onde reaparece (v93):** tela final reaberta escolhe alvo em janela de
  45 min (`leitura_filas.dart:4038-4064`); reajuste recalculado a cada
  encerrada (`:4310-4370`, gravado `:4494`/`:4599`); confirmado definido
  em `lib/models/lancamento.dart:418-424`.
- **Buraco provado:** trava `confirmadoImutavel`
  (`leitura_filas.dart:4453-4468`) só arma com `valorFinalVisto>0` ou
  final >3×; confirmada sem final visto (fechamento sem tela final ou
  confirmação manual, `lib/screens/tela_corridas.dart:772-789`) +
  releitura com final maior ≤3× sem excesso ⇒ volta a reajuste e sai do
  bruto. Comentário `:4438-4441` promete proteger; código não. Final
  menor também é exceção (`:4459-4462`) e pode baixar valor confirmado
  (`:4156`) ou reabrir reajuste (`:4352`). Mesmo com trava,
  `valorFinalVisto` é sobrescrito sem guarda (`:4596-4598`).
- **Causa:** mecanismo provado; qual buraco disparou no aparelho do id 14
  é hipótese sem foto/evento no pacote.

### id 15 (v91/V1) — "em corrida" preso bloqueando atualizar; `R$ 8.63`

- **Prova:** foto card Comfort R$ 8.63, "Est. R$2,78/km", "+15% ganhos";
  sequência fechamento 13:40 → evento 13:42 → feedback 13:43.
- **Formato — corrigido:** `leitura_parser.dart:877-879` casa `R$ 8.63`;
  OCR normaliza em `:309-312`; R$/km excluído por sufixo
  `leitura_parser.dart:945-951` e `LeitorDecisoes.java:198-205`;
  `+15%` sem R$ não é candidato. **Ressalva:** exclusão é por linha
  inteira — principal na mesma linha que "dinamico"
  (`leitura_parser.dart:915`, nativo `:3621-3622`) some junto. Sem teste
  de regressão do formato exato (fila).
- **Bloqueio manual — corrigido:** botão só desabilita verificando/
  baixando (`lib/screens/tela_conta.dart:125`, handler `:913-951`);
  nativo sem checagem de corrida (`AtualizacaoAutomatica.java:918-953`).
- **Estado preso continua:** último sinal forte
  (`CorridaAccessibilityService.java:1351-1360`) + janela 90 min
  (`AtualizacaoAutomatica.java:129`, `:355-368`); sem encerrada vista,
  "em corrida" dura até 90 min. Notificação automática espera por desenho
  (`lib/services/atualizacao.dart:88-93`). Texto da tela ainda diz
  "espere fechar" (`atualizacao.dart:259-274`) — parece bloqueio sem ser.

### id 16 (v93/V2) — bônus missão, captureId, card sem pouso

- **Bônus missão R$28 — causa provada no texto:** `missao|parabens` tem
  zero ocorrências no parser/nativo. `leitura_parser.dart:345-350`:
  `encerradaForte` casa "voce ganhou" por substring — a tela
  "Parabéns! Você ganhou R$28" vira encerrada forte, desarma bloqueios de
  campanha (`:358-381`), marca `valorFinalInequivoco`
  (`:1676-1683`) e grava o R$ como valor da seção (`:1038-1044`,
  `:1076-1086`); exclusões de valor são por linha sem
  parabens/missao/ganhou (`:885-929`). Aplicação pula trava de
  divergência (`leitura_filas.dart:4176`). Destino: `_localPlausivel`
  (`leitura_parser.dart:11-48`) não bloqueia missão; destino = último
  local da tela (`:1428-1472`), sobrescreve base
  (`leitura_filas.dart:4549-4551`). Nativo reforça:
  `CorridaAccessibilityService.java:890-893`, `:3306-3338`,
  `LeitorDecisoes.java:213-227` sem missao/parabens/bonus. Falta: layout
  exato da tela e qual alvo recebeu — foto ausente (defeito abaixo).
- **captureId ausente/invertido — explicado:** nasce só na oferta
  (`CorridaAccessibilityService.java:1992-1999`); aceite/andamento/
  encerrada vão sem id (`:2083-2092`) e o Dart inventa id por evento
  (`leitura_filas.dart:1933-1935`). Transição usa global do evento
  corrente (`:1906-1921`); expirados atribuídos ao evento que disparou
  (`:1951-1964`). Cancelamentos criam corrida sem captureId
  (`:2789-2805`, `:2956-2972`); legado default vazio
  (`lib/models/lancamento.dart:369`). Contador cruza transições da
  janela do log com todas as corridas gravadas
  (`lib/services/leitura_servico.dart:486-502`,
  `lib/screens/tela_conta.dart:684` sem filtro) — denominadores
  diferentes produzem 9 com corrida/0 transições e 33 sem.
- **Card 99 R$19,10 sem pouso — hipóteses ordenadas:** resgate conferir
  deveria pousar valor+km/tempo (`CorridaAccessibilityService.java:
  6055-6127`, `LeitorDecisoes.java:188-190`). Sem pouso: (1) OCR sem
  valor ou sem km/tempo ⇒ descarte sem discriminador (`:6094-6112`);
  (2) captura encerrada antes do OCR terminar — encerrada/espera fecha
  todas as capturas do pacote (`:4697-4703`), validade 30 s (`:4529`);
  (3) erro de OCR/foto (`:5651-5667`, `:5486-5507`). Escolher exige o
  resumo por captureId (`:4631-4667`) do pacote.
- **Valores nomeados:** R$/km excluído; "tarifa base" excluída no Dart
  (`leitura_parser.dart:904`) mas não no OCR nativo
  (`LeitorDecisoes.java:213-226`); "base" e "parada" soltos viram
  candidatos e contaminam identidade (`leitura_parser.dart:1011-1015`,
  `:1231-1236`, `:1328-1338`).
- **Pendente sem valor/km:** nasce sem campo obrigatório
  (`leitura_filas.dart:4118-4136`, portas `:3869-3890`/`:3803-3806`);
  fecha pendente-valor (`:4508-4513`) ou expira (`:4833-4836`). Estado
  desenhado, não vazamento.
- **Dedupe após pouso:** tombstone por captureId/cycleId/hash
  (`leitura_filas.dart:527-534`) com hash incluindo km
  (`:132-149`) — releitura com km divergente não é bloqueada.

### id 17 (v93/V2) — throttle, contadores, foto ausente, divergências

- **Foto ausente — provado:** validade 30 min
  (`CorridaAccessibilityService.java:572-573`), slot único sobrescrito
  (`:569-571`), foto só nasce na oferta (`:2035`), encerrada/missão
  nunca fotografada, descarte recicla sem guardar (`:6014-6113`).
  Ausência é o comportamento esperado quando o último OCR pousado tem
  >30 min. `lib/services/feedback_central.dart:101-118` nem trata
  imagem; ausência declarada em `leitura_servico.dart:708`.
- **Throttle 90 — mecanismo provado:** decisão
  `CorridaAccessibilityService.java:1518-1557` (<1000 ms mesma janela ou
  ≥3 coletas/s); card só fura com sinal forte lido da subárvore do
  evento, teto 300 nós (`:1630-1675`, `DetectorOferta.java:224-226`).
  Card sem texto na árvore ou em janela irmã = sem farejo = throttle —
  exatamente o card que precisava da foto. Rechecagem +450 ms sem fila
  de retry (`:1608-1627`). Qual subcausa domina os 90: falta dump do
  evento-fonte. Literal `ocr-throttle` não existe; motivo real
  `throttle-sem-sinal-forte` (`:1532-1535`), contagem pós-dedupe de 30 s
  (`TaxonomiaFalha.java:127-154`).
- **Contadores negativos — causa provada:**
  `CorridaAccessibilityService.java:512-550` subtrai base congelada sem
  clamp (`:539`); base congelada na troca de versão (`:483-505`);
  `zerarContadores` (`:315-364`) zera contadores mas não a base — e
  zerar é rotina pós-feedback (`leitura_servico.dart:1129-1138`).
  Delta = pós-zero − base pré-zero = negativo (−1040). Correção mínima:
  zerar/re-congelar base junto, e/ou clamp declarado.
- **Viagem 0,0 km valor cheio — provado em 3 camadas:** plausibilidade
  só testa R$/km se km>0 (`leitura_parser.dart:1584-1603`); fechamento
  não olha km (`leitura_filas.dart:4506-4517`); bruto entra cheio sem
  km (`lib/models/lancamento.dart:418-424`, km confirmado `:432-433`).
- **Duplicado R$16,21 km diferente — por desenho:** identidade separa
  km ≥0,2 (`leitura_filas.dart:183-187`); aceite não pontua kmDestino
  (`:1102-1104`); mesmo alvo exige km ≤0,1 (`:3393-3407`) — segundo
  aceite fecha anterior e nasce outra (`:3442-3545`).
- **Contadores que não fecham — unidades diferentes:** cards vistos =
  aparição enfileirada (`CorridaAccessibilityService.java:3840`); OCR
  disparado = tentativa/recaptura (`:5106`); OCR com valor conta antes
  do gate (`:6045`); sem captura = evento de falha sem dedupe por
  aparição (`:4894`), incluindo não-terminais com retry; card capturado
  = registro que herdou valor (`leitura_filas.dart:2420`, `:4199-4208`).
  18=18 é coincidência, não partição; frase que junta sugere o contrário
  (`leitura_servico.dart:373-381`).

## Reconciliação verdade de rua 31/12/2026 — feedback 18 (pacote aberto)

Fonte: vídeo do histórico Uber + vídeo do histórico 99 enviados pelo
motorista na noite de 31/12, print do app às 23:11 (Conferir 6, Feitas 13)
e feedbacks 16/17 já documentados acima. Sanitizado: só bairro/cidade, sem
nome de passageiro nem endereço completo. Hora do histórico = hora exibida
pela plataforma (provável início/registro; não presumir). Pacote do
pacote do feedback 18 aberto e documentado no id 18 acima (sem imagem);
o que o pacote não decide continua marcado como lacuna, não como fato.

### Verdade de rua — Uber Comfort (15 corridas, R$ 344,47, 122,34 km)

| Hora | Valor | km | duração |
|---|---|---|---|
| 20:33 | R$ 46,40 | 15,77 | 21m40 |
| 20:03 | R$ 31,60 | 14,33 | 24m58 |
| 19:40 | R$ 30,35 | 11,84 | 19m01 |
| 19:14 | R$ 18,54 | 4,80 | 12m12 |
| 17:24 | R$ 28,21 | 8,26 | 11m37 |
| 15:57 | R$ 23,17 | 10,71 | 17m04 |
| 15:50 | R$ 16,21 | 3,39 | 7m46 |
| 15:05 | R$ 13,77 ↑ | 4,24 | 15m30 |
| 14:56 | R$ 10,26 | 1,48 | 3m51 |
| 14:27 | R$ 19,11 ↑ | 11,25 | 15m52 |
| 14:00 | R$ 22,08 | 8,59 | 18m42 |
| 13:37 | R$ 18,04 ↑ | 3,35 | 15m12 |
| 13:22 | R$ 10,00 | 0,93 | 3m59 |
| 12:37 | R$ 20,55 ↑ | 2,28 | 16m31 |
| 11:51 | R$ 36,18 | 21,12 | 24m56 |

Separado, não é corrida: missão R$ 28,00 às 15:25 + missão R$ 28,00 às
15:24 (7/7 viagens) = R$ 56,00; cancelada pelo usuário R$ 0,00 às 15:49.

### Verdade de rua — 99 (4 corridas, R$ 155,78; histórico sem km/min)

| Hora | Valor | categoria | rota bairro/cidade |
|---|---|---|---|
| 21:41 | R$ 51,90 | Pop | Jardim dos Oliveiras, Campinas → Parque Emília, Hortolândia |
| 21:07 | R$ 18,70 | Pop | Sousas, Campinas → Jardim (truncado no vídeo) |
| 17:54 | R$ 68,83 | Pop | Jardim das Paineiras → Jardim das Paineiras, Campinas |
| 15:26 | R$ 16,35 | Pop Express | Botafogo → Cambuí, Campinas |

**Total de rua: 19 corridas, R$ 500,25 + R$ 56,00 de missão =
R$ 556,25.**

### App às 23:11 — Conferir (6), todos Uber Comfort; Feitas (13)

Conferir: 20:36 R$ 46,40 0,3 km/2 min reajuste (Joaquim Egídio);
20:35 R$ 0 5,3 km/6 min aguardando; 20:05 R$ 0 1,1 km/2 min
(Barão Geraldo → Barão Geraldo); 20:05 R$ 5,00 18,0 km/4 min reajuste
(Vila Industrial → Vila Industrial); 20:04 R$ 0 1,2 km/2 min
(Barão Geraldo → Barão Geraldo); 19:40 R$ 0 16,0 km/18 min
(Barão Geraldo → Barão Geraldo). Feitas (13) não listadas no print —
só o topo, parcial visível "99 R$ 18,40" (lacuna abaixo).

### Cruzamento rua × app

- **Contagem fecha por coincidência, composição não:** rua tem 19
  corridas; app tem 13 + 6 = 19 registros, mas 6 são
  fragmentos/conferir da noite e ao menos 2 missões viraram corrida nos
  feedbacks 16/17 — logo há corrida real sem registro fechado
  compensando fragmento/missão.
- **20:33 fragmentada em 2 registros:** real R$ 46,40/15,77 km/21m40 →
  app partiu em 20:35 R$ 0/5,3 km aguardando + 20:36 R$ 46,40/0,3 km/
  2 min reajuste: valor certo, km/min de fragmento (embarque?),
  identidade perdida entre card e aceite.
- **20:03 fragmentada em 3 registros, R$ 5,00 sem origem:** real
  R$ 31,60/14,33 km/24m58 → app 20:04 R$ 0/1,2 km, 20:05 R$ 5,00/
  18,0 km/4 min, 20:05 R$ 0/1,1 km: uma corrida, três fragmentos,
  nenhum com valor/km reais. R$ 5,00 não existe na rua (hipótese:
  taxa/espera/parcial lida como valor — prova falta, pacote 18).
- **19:40 valor perdido:** real R$ 30,35/11,84 km/19m01 → app 19:40
  R$ 0/16,0 km/18 min aguardando: hora e duração batem, valor perdido,
  km é estimativa de card (16,0 ≠ 11,84).
- **Missão como corrida, provado contra a rua:** a rua tem 2 × R$ 28,00
  separados (15:24/15:25, fora das corridas); os feedbacks 16/17
  mostram R$ 28,00 como valor de corrida fechada ×2, sem km de viagem.
  Mecanismo no código já documentado no id 16 acima
  (`leitura_parser.dart:345-381`, `:885-929`, `:1038-1086`;
  `leitura_filas.dart:4176`; `LeitorDecisoes.java:213-227`).
- **Duplicado R$ 16,21, provado contra a rua:** uma corrida real
  (15:50, R$ 16,21/3,39 km) × dois registros no feedback 17
  (R$ 16,21 em 3,5 km e em 4,5 km). Mecanismo já documentado no id 17
  acima (`leitura_filas.dart:183-187`, `:1102-1104`, tombstone
  `:132-149`/`:527-534`).
- **11:51 confirma o id 13:** R$ 36,18/21,12 km na rua (v91); o app
  registrou R$ 0 fragmentado — defeito do V1 já documentado.
- **Card 99 R$ 19,10 (feedback 16) não consta no histórico 99:**
  recusada/expirada ou não aceita; se não aceitou, não pousar era o
  correto — aceite desconhecido, não presumir.
- **Cancelada 15:49 R$ 0,00 não deve virar registro;** sem prova no
  print de que virou.

### Lacunas declaradas desta reconciliação

- Feitas (13) sem lista no print nem no pacote: as 99 de 17:54
  (R$ 68,83), 21:41, 21:07 e 15:26 não têm correspondência visível; os
  recentes do pacote são os Conferir listados no id 18.
- Topo das Feitas "99 R$ 18,40" ≠ rua R$ 18,70 (21:07): divergência de
  R$ 0,30 a confirmar (leitura parcial do print).
- Origem do fragmento R$ 5,00 (20:05) sem prova ainda.
- Histórico 99 não exibe km/min: km/min das 4 corridas 99 desconhecidos.
- Pacote do feedback 18 aberto **sem imagem** e com log da noite
  (19:48–20:26, 16 registros CAS/ENT/CLS) sem valor/km: fragmentação
  da noite (20:33/20:03/19:40) segue provada no resultado contra a
  rua, não no mecanismo por fragmento — o mecanismo candidato já
  documentado é captureId ausente/zerado (ids 16–18:
  `CorridaAccessibilityService.java:1992-1999`, `:2083-2092`;
  `leitura_filas.dart:1933-1935`) e pendente sem valor/km ou com
  valor presente sem fechar (`leitura_filas.dart:4118-4136`,
  `:4508-4513`). Origem do R$ 5,00 continua sem prova.

## Feedback 19 — 01/01/2027, v94 (1.87.1) / Motor V3, pacote recebido

Aviso da caixa central: id 19, 01/01/2027 15:33 America/Sao_Paulo,
versão 1.87.1 (94), relato vazio. Print do motorista às 15:33, aba
Corridas: **Conferir (7)**, todos **R$ 0,00 aguardando valor**:

| Hora | App/categoria | km | min | bairro/cidade sanitizado |
|---|---|---|---|---|
| 14:55 | Uber UberX | 4,6 | 8 | Jardim Novo Campos Elíseos → mesmo bairro |
| 14:50 | Uber Comfort | 0,4 | 1 | não exibido |
| 14:50 | Uber | 0,1 | 1 | Centro → Jardim Novo Campos Elíseos |
| 14:34 | 99 | — | — | não exibido |
| 13:29 | Uber Comfort | 4,2 | 3 | Jardim Campos Eliseos, Campinas → mesmo bairro |
| 12:16 | Uber Comfort | 6,5 | 11 | Vila Real, Hortolândia → Vila Real |
| 12:13 | Uber | 8,0 | 13 | Jardim Amanda I → não exibido |

### Leitura provada pelo print

- **Não está de todo ruim:** 7 registros nasceram e ficaram visíveis em
  Conferir, fora do bruto confirmado; 6/7 têm km e minutos, 5/7 têm
  bairro/cidade. Nenhum valor inventado entrou como confirmado.
- **Defeito central:** 7/7 sem valor capturado. O V3 registrou a
  corrida, mas não fechou o dinheiro de nenhuma das sete no print.
- **Fragmento provável às 14:50:** dois registros Uber no mesmo minuto,
  0,4 km/1 min e 0,1 km/1 min, um deles Centro → Jardim Novo Campos
  Elíseos. Compatível com fragmentação embarque/viagem; sem verdade de
  rua e sem pacote aberto, não é duplicidade provada.
- **99 mais fraca no print:** o registro 99 das 14:34 não tem km, min
  nem bairro exibidos.

### Complemento — pacote aberto (extrato sanitizado)

Pacote do id 19 aberto no painel e reduzido a contadores, sem nome,
e-mail ou endereço completo:

| Contador do pacote | Valor |
|---|---|
| Eventos recebidos | 11.328 |
| Cards de oferta vistos | 122 |
| OCR disparado | 119 |
| OCR com valor | 53 |
| Valor capturado do card | **0 corrida(s)** |
| Valor lido da tela | **0 corrida(s)** |
| captureIds listados | 22 |
| Transições no log por captureId | **0** |
| Cofre de fotos | **4/4 slots** |
| Corridas recentes | as 7 em Conferir do print, todas R$ 0,00 |

#### O que o funil prova

- **O olho vê dinheiro; o pouso não.** OCR achou valor em 53 de 119
  disparos (44,5%), mas nenhuma corrida nasceu com valor do card nem
  com valor lido da tela. A quebra está **depois** do OCR nativo e
  **antes** do registro com valor — não é "OCR nunca leu".
- **Cofre de fotos funcionou:** 4/4 slots, contra a ausência de foto
  dos ids 17 e 18. Coleta obrigatória provada neste pacote.
- **Identidade continua muda:** 22 captureIds nas corridas recentes e
  0 transições no log. O pacote lista quem nasceu, mas não reconstrói
  o caminho de nenhuma captura.
- Registro sem valor ficou fora do bruto (Conferir), sem valor
  inventado — a invariante de dinheiro segurou; a de captura, não.

#### Causa provada × hipótese (arquivo:linha, main do merge do id 19)

Provado pelo código + contadores:

1. `contOfertaOcrValor` incrementa em
   `CorridaAccessibilityService.java:6744` (`if (r.valor > 0)`)
   **antes** do discriminador pós-OCR (`:6756-6820`) e do
   enfileiramento (`:6845-6848`). Logo, 53 é "OCR reconheceu número",
   não "53 pousaram": descarte por sem-discriminador
   (`:6795-6819`, motivo `ocr-sem-discriminador-descartado`) acontece
   depois do contador e não aparece nele.
2. Os contadores de pouso só sobem no casamento Dart:
   `valoresDoCard`/`valoresLidosDaTela` em
   `lib/services/leitura_filas.dart:2430-2431` (casamento retroativo)
   e `:4211-4217` (`cardConfirmado` com valor). Zero nos dois prova
   que **nenhum** retrato com valor casou com aceite/registro — nem
   pelo caminho normal, nem pelo retroativo.
3. Transição 0 é defeito de observabilidade provado no resultado: a
   tabela conta `cap=` do log mascarado
   (`lib/services/motor_v3_invariantes.dart:163-166`) e a linha
   `[CICLO]` só carrega `cap=` se `captureId` não estiver vazio
   (`lib/services/rastreio_ciclo.dart:114-118`). Com 22 ids nas
   corridas e 0 `cap=` no log, ou as transições Dart nasceram sem
   captureId, ou a janela do log não as reteve — o pacote não
   distingue, e essa indistinguibilidade é o defeito.
4. Aceite sem retrato casado nasce sem valor por desenho atual e só
   etiqueta a falha (`lib/services/leitura_filas.dart:3853-3876`,
   `aceite-sem-retrato`/`aceite-ambiguo`): é o caminho compatível com
   as 7 em Conferir R$ 0,00 com km/bairro.

Hipótese, **não** provada sem as linhas por captura do pacote:

- Repartição dos 53 entre descarte sem discriminador, retrato
  expirado antes do aceite, casamento ambíguo recusado e parse Dart
  do evento OCR. O extrato não traz `pouso=` por captureId
  (`CorridaAccessibilityService.java:5149-5160` grava o resumo
  nativo; ele não veio no extrato), então nenhuma dessas saídas pode
  ser nomeada como a causa das sete.
- Fragmento das 14:50 segue provável, não provado: sem verdade de
  rua, dois registros no mesmo minuto não fecham duplicidade.

#### Correção que este feedback exige (entrada V3/Fênix)

1. Contador de OCR com valor tem de ter contrapartida de destino:
   cada OCR com valor termina em pouso nomeado (enfileirado,
   descartado-sem-discriminador, missão, captura encerrada) e o
   pacote soma os destinos — 53 sem destino é o buraco.
2. Transição `[CICLO]` sem `cap=` com corrida tendo captureId é
   proibida: ou a transição carrega o id, ou o pacote declara quantas
   transições perderam o id e por quê.
3. Valor reconhecido pelo OCR e não casado não pode sumir: retrato
   com valor que expira sem aceite vira Conferir com o valor
   provisório e motivo, fora do bruto — nunca R$ 0,00 silencioso.
