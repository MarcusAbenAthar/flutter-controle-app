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

## Lacunas declaradas

- Ids 6–9: nenhum registro encontrado nas fontes consultadas (memória do
  projeto, manual, checklist). Se existirem na caixa central, nunca foram
  triados/registrados — marcar como lacuna, não preencher de memória.
- Id 3: só consta a leitura dos contadores; relato, versão e desfecho não
  registrados.
- Pacotes completos (com imagem) foram abertos nos ids 13, 14 (sem imagem),
  15, 16 e 17 (17 sem imagem no pacote). Nos demais, a evidência é o relato/contadores da
  época.
- Feedback de fim de dia de 31/12/2026 (V2 rodando o dia todo) ainda vai
  chegar e entra nesta tabela antes do desenho do V3 fechar.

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
