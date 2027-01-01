# Motor V2 — o motor novo (v93 / 1.87.0, em uso)

## Desenho aprovado (31/12/2026, com prova visual antes)

1. **Dois olhos, um cérebro.** Olho Uber e olho 99 separados (layout,
   vocabulário, categoria e estado próprios); um cérebro único decide
   dinheiro — reajuste, cancelamento, encerramento e total do dia passam
   pela mesma porta, sempre com identidade.
2. **Identidade desde o nascimento.** Cada aparição de card nasce com
   `captureId`; árvore, OCR, imagem, aceite, andamento, encerramento e
   notificação carregam o mesmo id. Sem identidade, nada confirma dinheiro:
   fica "conferir", editável, fora do bruto. Imagem guardada é a do
   captureId, nunca "última imagem solta".
3. **Coleta que não falta.** Card na tela = coleta obrigatória: árvore
   primeiro, faltou campo o OCR dispara na hora naquela janela, sem sniff
   bloqueando e sem gate silencioso. OCR ancorado no valor principal do
   topo do card; R$/km e taxa de espera são campos nomeados, nunca
   candidatos a valor. Formatos reais: `R$36,18` sem espaço, `R$ 8.63` e
   `21.12 km` com ponto, `6,6 km` com vírgula, metros no embarque. Todo
   descarte com motivo nomeado e contado; contadores disparo×foto×OCR×pouso
   por captureId.
4. **Aceite confirma, nunca cria.** Aceite antes do card aguarda sem
   fragmento; aceite repetido é idempotente (não cancela, não duplica);
   Radar/"Selecionar" e lista 99/"Escolher" nunca registram sozinhos;
   agendada só confirma ganho no embarque e agendada cancelada morre;
   corrida confirmada é estado final, não volta para confirmação.
5. **Estado por app isolado.** Encadeada da Uber não mexe na 99. Total do
   dia nunca entra como valor de corrida; plausibilidade valor×km×tempo em
   todas as fontes.
6. **Diagnóstico invisível.** Diagnóstico+log uma coisa só, sem tela
   verbosa, sem botões de gerar/compartilhar/salvar/apagar, sem toggle.
   Coleta de telas obrigatória e sempre ativa, local no aparelho; nada sai
   sem o toque. Enviar feedback monta **um** pacote automático (logs +
   telas + contadores por captureId); 10 s após o envio, logs zerados no
   celular (falha de envio não zera). Na Conta: estado do monitoramento em
   uma linha + botão enviar feedback.
7. **Sem IA** (descartada pelo Marcus em 31/12/2026).

Junto na v93, fora do motor: favoritos+recentes no Orçamento (nome+endereço
encontráveis na busca de início/destino sem rede, recentes últimos 10, por
motorista, local no aparelho) e a correção do feedback 15 (comando manual de
atualizar nunca bloqueado por estado "em corrida" preso).

## O que mudou em relação ao V1

Ver [MOTOR-V1.md](MOTOR-V1.md) para os defeitos que motivaram cada peça.
Resumo: identidade única de ponta a ponta, olhos separados por app, coleta
obrigatória sem gate silencioso, OCR ancorado, aceite idempotente,
diagnóstico invisível com coleta sempre ativa e pacote único.

## Defeito conhecido do V2

- **Feedback 16 (31/12/2026, v93, relato vazio) — pacote aberto, foto
  vista**: o motor novo falhou também no primeiro dia de rua. Defeitos
  provados no pacote (detalhe em [HISTORICO-FEEDBACK.md](HISTORICO-FEEDBACK.md)):
  - **Bônus de missão como valor (indício forte)**: dois registros
    R$ 28,00 idênticos com km muito diferentes (0,9 e 4,5) e destino
    contaminado por texto de missão ("Parabéns! Você ganhou R$ 28/…") —
    texto de missão/bônus entrou como fonte de valor/destino.
  - **Rastreabilidade ausente**: 9 captureIds (transicoes=0, corridas=1),
    33 registros sem captureId; pacote não discrimina
    disparo→foto→OCR→pouso por captureId. Cards 32, OCR disparado 32,
    com valor 16 (50%), sem captura 46.
  - **Card fotografado sem pouso visível**: foto do pacote é card 99
    R$ 19,10 (dinâmico 1,5x, base R$ 3,46 incl., parada R$ 0,70 incl.,
    viagem 19 min/7,9 km) que não aparece nas corridas recentes —
    aceite/recusa desconhecidos, não presumir.
  - **Pendentes incompletos**: registro pendente sem valor e sem km de
    viagem; outro pendente R$ 6,70/2,0 km. Descarte dedupe após pouso
    (15:38:04).
- Hipótese do Marcus a verificar: a detecção do card 99 funcionava no V1 e
  pode ter piorado no olho novo; transplantar a detecção antiga pode fechar
  a 99 (pauta do [MOTOR-V3.md](MOTOR-V3.md)).


- **Feedback 17 (31/12/2026 16:43, v93, relato vazio) — pacote aberto,
  sem imagem** (140.083 caracteres/1.997 linhas; nenhuma imagem OCR
  ≤30 min). Defeitos provados nos contadores/registros:
  - **Inversão captureId**: 37 ids, 41 transições, 9 corridas; os 9 com
    corrida têm 0 transições, 28 sem corrida concentram as 41; 33
    registros sem captureId (lista 42, só 9 com corrida). Transição e
    pouso em identidades diferentes.
  - **Contadores sem escopo de versão**: global mistura versões e as
    antigas aparecem negativas (v92 −1.040). Recorte v93: eventos 24,
    ofertas 7, aceites 5, encerradas 5, valor do card 3, cards 20 —
    contra global eventos 3.272 (Uber 3.115, 99 157), valor do card 1,
    valor da tela 0, OCR 23/com valor 7, sem captura 18.
  - **Bônus de missão repetido**: R$ 28,00 sem km ×2 nas fechadas, mesmo
    padrão do id 16. Mais fechadas divergentes: R$ 10,80 e R$ 10,41
    (99) com viagem 0 km fechando cheio; R$ 16,21 em 3,5 km (99) e
    duplicado em 4,5 km; R$ 19,11/9,4 km, R$ 22,08/8,5 km,
    R$ 12,19/3,2 km.
  - **Throttle é a maior falha**: 290 falhas (214+76; Uber 262, 99 28),
    throttle 90, janela 19, captura-falhou 12, tipo 9, delta 6,
    descartados 7.
  - **Foto ausente do pacote**: sem imagem ≤30 min, o pacote perde a
    prova visual justamente no feedback que deveria trazê-la.

## Limites declarados

- CI/suíte verdes não provam rua nem aparelho; instalação nos testers e
  prova de rua (≥30 corridas, ≥3 dias, ≥95% completas, zero duplicadas,
  zero nomes) abertas.
- Notificação com app fechado não foi redesenhada no V2 (fila conhecida).
- Foto na graça pós-aceite pode não sair se a tela já virou aceite (valor
  pendente editável nesse caminho); zeramento pós-feedback não acontece se
  o app fechar dentro dos 10 s.
- Cancelamento inferido só por toast puro não acontece mais: exige card
  novo como evidência positiva (trade-off consciente).
- Formato `R$ 8.63` (ponto decimal) é aceito pelo parser nos dois caminhos,
  mas ainda sem teste de regressão com o formato exato — listado para a
  próxima versão.

## Defeitos com prova no código (auditoria 31/12/2026)

Arquivo:linha de cada defeito provado nos feedbacks 13–17. Detalhe e
prova do pacote em [HISTORICO-FEEDBACK.md](HISTORICO-FEEDBACK.md).

| Defeito | Onde mora no código | Estado |
|---|---|---|
| Missão "você ganhou R$28" vira valor/destino | `lib/services/leitura_parser.dart:345-381` (encerrada forte desarma bloqueio), `:885-929` (exclusão por linha sem missao/parabens), `:1038-1086`, `lib/services/leitura_filas.dart:4176`, destino `:1428-1472` + `leitura_filas.dart:4549-4551`; nativo `CorridaAccessibilityService.java:3306-3338`, `LeitorDecisoes.java:213-227` | Aberto |
| captureId ausente/invertido | nasce só oferta `CorridaAccessibilityService.java:1992-1999`; aceite sem id `:2083-2092`; id inventado por evento `leitura_filas.dart:1933-1935`; cancelamento sem id `:2789-2805`/`:2956-2972`; contador denominadores distintos `leitura_servico.dart:486-502` | Aberto |
| Foto ausente janela 30 min / slot único | `CorridaAccessibilityService.java:569-573`, foto só oferta `:2035`, descarte recicla `:6014-6113`; `feedback_central.dart:101-118` sem imagem | Aberto |
| Card fotografado sem pouso | resgate conferir `CorridaAccessibilityService.java:6055-6127`; captura encerrada fecha todas `:4697-4703`, validade 30 s `:4529` | Hipóteses ordenadas |
| Throttle come card (90) | decisão `:1518-1557`; sinal forte só subárvore ≤300 nós `:1630-1675` + `DetectorOferta.java:224-226`; rechecagem sem retry `:1608-1627` | Aberto |
| Contadores negativos entre versões | delta sem clamp `CorridaAccessibilityService.java:512-550`; zerar não toca base `:315-364` × rotina pós-feedback `leitura_servico.dart:1129-1138` | Aberto, correção mínima conhecida |
| Viagem 0 km fecha valor cheio | `leitura_parser.dart:1584-1603`; `leitura_filas.dart:4506-4517`; bruto `lib/models/lancamento.dart:418-424` | Aberto |
| Duplicado mesmo valor km diferente | identidade separa km≥0,2 `leitura_filas.dart:183-187`; aceite não pontua kmDestino `:1102-1104`; tombstone hash com km `:132-149`/`:527-534` | Aberto |
| Pendente sem valor/km | nasce sem obrigatório `leitura_filas.dart:4118-4136`; fecha pendente `:4508-4513`, expira `:4833-4836` | Desenhado, sem destino nomeado no pacote |
| Contadores unidades distintas (18=18) | incrementos `CorridaAccessibilityService.java:3840`/`:5106`/`:6045`/`:4894`; capturado `leitura_filas.dart:2420` | Aberto |
| Card dinâmico morre no gate nativo (id 13) | Dart destravou `leitura_parser.dart:380-398`; nativo ignorada `CorridaAccessibilityService.java:936-949`/`:3482` antes da oferta `:3518-3558` | Aberto |
| Confirmada volta a reajuste (id 14) | trava só com final visto ou >3× `leitura_filas.dart:4453-4468`; final menor exceção `:4459-4462` | Aberto |
| Estado "em corrida" preso 90 min (id 15) | sinal `CorridaAccessibilityService.java:1351-1360`; janela `AtualizacaoAutomatica.java:129`/`:355-368`; manual liberado `tela_conta.dart:125` | Manual corrigido; estado continua |
| Base/parada viram candidatos | Dart só "tarifa base" `leitura_parser.dart:904`; OCR nativo nem isso `LeitorDecisoes.java:213-226`; contaminação `:1011-1015`/`:1231-1236` | Aberto |
| Formatos R$36,18 / 21.12 km / R$ 8.63 | `leitura_parser.dart:877-879`/`:1126`/`:309-312`; nativo `:955-964` | Corrigido; falta regressão formato exato 8.63 |

## Defeitos provados contra a verdade de rua (31/12/2026, feedback 18)

Reconciliação completa em
[HISTORICO-FEEDBACK.md](HISTORICO-FEEDBACK.md) (seção feedback 18):
rua = Uber 15 corridas/R$ 344,47 + 99 4 corridas/R$ 155,78 = 19
corridas/R$ 500,25, mais R$ 56,00 de missão fora das corridas; app às
23:11 = Conferir 6 + Feitas 13. A contagem 19 = 19 fecha por
coincidência; a composição não fecha. Defeitos do V2 agora provados
contra a rua, não só contra o pacote:

- **Fragmentação card→aceite→fecho (noite de 31/12):** 20:33 real
  R$ 46,40/15,77 km virou 2 registros (R$ 0/5,3 km aguardando +
  R$ 46,40/0,3 km reajuste); 20:03 real R$ 31,60/14,33 km virou 3
  fragmentos (R$ 0/1,2 km, R$ 5,00/18,0 km sem origem na rua,
  R$ 0/1,1 km), nenhum com valor/km reais; 19:40 real R$ 30,35 perdeu
  o valor (R$ 0/16,0 km aguardando, km de estimativa de card).
  Mecanismo candidato já documentado na tabela acima — captureId
  ausente/invertido (`CorridaAccessibilityService.java:1992-1999`,
  `:2083-2092`; `leitura_filas.dart:1933-1935`) e pendente sem
  valor/km (`leitura_filas.dart:4118-4136`, `:4508-4513`); qual buraco
  disparou em cada fragmento depende do pacote 18 (lacuna declarada).
- **Missão como corrida — provado:** a rua separa 2 × R$ 28,00 de
  missão (15:24/15:25) das corridas; o V2 fechou R$ 28,00 como valor
  de corrida ×2 (feedbacks 16/17). Código já citado na tabela acima
  (`leitura_parser.dart:345-381`, `:885-929`, `:1038-1086`;
  `leitura_filas.dart:4176`; `LeitorDecisoes.java:213-227`). Deixa de
  ser "indício forte": contra a rua, é fato.
- **Duplicado mesmo valor — provado:** uma corrida real de R$ 16,21
  (15:50, 3,39 km) gerou dois registros (3,5 km e 4,5 km, feedback
  17). Código já citado na tabela acima (`leitura_filas.dart:183-187`,
  `:1102-1104`, tombstone `:132-149`/`:527-534`).
- **Lacunas que o V2 não deixa fechar:** Feitas (13) sem lista no
  print e pacote 18 em abertura impedem conferir as 4 corridas 99
  (incl. R$ 68,83 das 17:54) e a divergência R$ 18,40 × R$ 18,70;
  origem do fragmento R$ 5,00 sem prova. Cancelada de 15:49
  (R$ 0,00) não deve virar registro — sem prova de que virou.

## Defeitos do pacote do feedback 18 (aberto, sem imagem)

Pacote de fim de dia (23:12, 2.383 linhas) **sem imagem pela segunda
vez seguida** (janela de 30 min, id 17:
`CorridaAccessibilityService.java:569-573`, `:2035`, `:6014-6113`).
Números que condenam o V2 no fechamento do dia:

- **Valor de card = 1** num dia de 19 corridas reais; OCR disparado
  120, com valor 60, sem captura 162 — funil que não fecha em unidade
  nenhuma (`CorridaAccessibilityService.java:3840`, `:4894`, `:5106`,
  `:6045`). Último destino `ocr-conferir-sem-discriminador`: valor
  achado e descartado sem discriminador.
- **Aceites do ciclo −67** (ofertas 396, encerradas 10, cards 148):
  contador negativo de novo, mesma causa do id 17
  (`CorridaAccessibilityService.java:512-550`, `:315-364`;
  `lib/services/leitura_servico.dart:1129-1138`).
- **18 captureIds com 0 transições e 0 corridas; 33 corridas sem
  captureId.** A identidade do desenho não carrega nenhum registro do
  dia (`CorridaAccessibilityService.java:1992-1999`, `:2083-2092`;
  `leitura_filas.dart:1933-1935`).
- **Pendente com valor presente e duplicado:** Conferir do pacote traz
  R$ 32,80/13,2 km e R$ 24,98 pendentes com valor, e R$ 31,99/13,2 km
  duplicado ×2 com captures diferentes (`leitura_filas.dart:4118-4136`,
  `:4508-4513`; duplicidade `:183-187`, `:1102-1104`,
  tombstone `:132-149`/`:527-534`).
- **Log da noite sem o dado:** 16 registros de falha 19:48–20:26
  (CAS/ENT/CLS) sem valor/km, justo na janela da fragmentação provada
  contra a rua — diagnóstico que não diagnostica.
