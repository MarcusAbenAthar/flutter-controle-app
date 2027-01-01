# Motor V3 — fusão do V1 com o V2 (implementação em auditoria)

**Definição do Marcus (31/12/2026): o V3 é a FUSÃO do V1 e do V2 — pegar o
melhor dos dois mundos e transformar no definitivo. Não é um terceiro
desenho do zero.**

Plano: Marcus põe o GPT para ajudar a criar o V3 à noite, sob o Piloto como
maestro/administrador de merges. Antes disso, o V2 roda o dia todo na rua e
o feedback de fim de dia entra como evidência. Entradas obrigatórias:
[HISTORICO-FEEDBACK.md](HISTORICO-FEEDBACK.md) completo, comparação V1×V2
([MOTOR-V1.md](MOTOR-V1.md) × [MOTOR-V2.md](MOTOR-V2.md)) e a análise
fechada do feedback 16 (pacote aberto, foto vista — defeitos abaixo).

## O que vem do V1

- **Detecção do card da 99 que já funcionava** — comparar olho 99 do V2 ×
  detecção antiga lado a lado e transplantar o que provadamente funcionava
  (dados, sinais, limiares), sem trazer os defeitos do pipeline antigo.
- Comportamentos corretos provados em entrada bruta: card completo fechando
  certo, encadeada perto/longe, agendada promovendo no embarque,
  Radar/lista sem aceite não registrando, fail-closed contra total do dia,
  gêmeos de mesmo valor e vazamento de nome/endereço.
- Qualquer outro trecho do V1 só entra com evidência de que funcionava na
  rua — nostalgia não é evidência.

## O que vem do V2

- **Identidade `captureId`** de ponta a ponta (árvore/OCR/imagem/aceite/
  andamento/encerramento/notificação), imagem amarrada ao captureId.
- **Dois olhos** (Uber/99 separados) + **cérebro único** de dinheiro.
- **Coleta obrigatória** com card na tela, sem sniff bloqueando nem gate
  silencioso; OCR ancorado (R$/km e espera nunca valor); formatos reais
  (`R$36,18`, `R$ 8.63`, `21.12 km`, `6,6 km`, metros).
- **Aceite confirma, nunca cria**; aceite repetido idempotente; confirmada
  é estado final.
- **Diagnóstico invisível**: coleta de telas obrigatória sempre ativa e
  local, um pacote automático no envio, logs zerados 10 s depois, Conta com
  estado em uma linha + botão.
- Contadores disparo×foto×OCR×pouso por captureId e descarte sempre com
  motivo nomeado.

## O que morre dos dois

Do V1 morre: pipeline único misturando Uber/99, identidade que se perde
entre captura e registro, imagem solta sem amarra, gate silencioso e sniff
bloqueando OCR, vocabulários "Aceitar" divergentes, diagnóstico verboso com
toggle e botões de log, teste com cenário já classificado sem parser/OCR
reais.

Do V2 morre: o que a análise do feedback 16 provou falhar (abaixo) — em
especial, se a detecção 99 nova perdeu para a antiga, o olho 99 do V2 é
substituído pelo transplante, não remendado.

## Entradas novas do feedback 16 (pacote aberto, foto vista)

1. **Texto de missão/bônus nunca é fonte de valor nem de destino.**
   Indício forte no pacote: dois R$ 28,00 idênticos (0,9 e 4,5 km) com
   destino contaminado por "Parabéns! Você ganhou R$ 28/…". Excluir
   missão/bônus/promocional da coleta de tarifa e de destino, com
   regressão de entrada bruta.
2. **`captureId` em 100% dos registros, 4 etapas discriminadas.** No
   pacote: 9 captureIds sem transições e 33 registros sem captureId;
   disparo→foto→OCR→pouso não auditável. V3: todo registro carrega
   captureId e o pacote discrimina as 4 etapas por captureId, com
   contadores que fecham (cards 32 × OCR 32 × com valor 16 × sem
   captura 46 precisam se explicar).
3. **Pendente sem valor/km não fecha.** Registro pendente sem valor e sem
   km de viagem não pode encerrar como se estivesse completo; fica
   "conferir" editável, fora do bruto, até completar ou expirar com
   motivo nomeado.
4. **Foto sempre amarrada ao captureId, com pouso rastreável.** A foto do
   pacote (card 99 R$ 19,10, três valores nomeados: principal, base
   R$ 3,46 incl., parada R$ 0,70 incl., além de R$ 1,80/km) não tem pouso
   correspondente visível nas corridas recentes. V3: imagem nasce e morre
   com o captureId; card fotografado sem pouso aparece no pacote com
   destino nomeado (aceito/recusado/expirado/descartado+motivo), nunca
   some em silêncio. Âncora no valor principal continua obrigatória.


## Entradas novas do feedback 17 (pacote aberto, sem imagem)

1. **Foto sem janela de 30 min.** Pacote id 17 veio sem imagem porque
   nenhuma captura OCR caiu nos últimos 30 min. V3: a foto do captureId
   mais recente relevante acompanha o pacote sem janela que a apague;
   feedback sem prova visual é defeito do diagnóstico, não do motorista.
2. **Contadores com escopo de versão, nunca negativos.** Global misturando
   versões com v92 em −1.040 não fecha conta. V3: todo contador nasce
   zerado por versão/motor, com escopo declarado no pacote, e recorte da
   versão em uso sempre presente e coerente com o global.
3. **Transição = corrida, captureId em 100%.** Inversão provada: 9 ids
   com corrida e 0 transições, 28 ids com 41 transições e sem corrida,
   33 registros sem captureId. V3: transição e pouso carregam o mesmo
   captureId; registro sem identidade não entra em lista nenhuma sem
   destino nomeado.
4. **Throttle não come card.** Maior falha nomeada: throttle 90 de 290
   (janela 19, captura-falhou 12, tipo 9, delta 6, descartados 7). V3:
   card na tela fura throttle ou reagenda recapture garantida com motivo
   contado — coleta obrigatória não pode ser a primeira vítima do limite.
5. **Viagem 0 km não fecha cheio.** R$ 10,80 e R$ 10,41 (99) fecharam com
   viagem 0 km. V3: km de viagem zero/ausente com valor cheio fica
   "conferir" editável, fora do bruto, até completar.
6. **Mesmo valor, km diferente = conferir.** R$ 16,21 em 3,5 km e
   duplicado em 4,5 km; R$ 28,00 sem km ×2 (missão, id 16+17). V3:
   duplicidade de valor com km divergente ou sem km nasce marcada
   "conferir", nunca fecha silenciosa.

## Regras de construção

1. **Prova visual antes do desenho**: abrir pacote/foto de cada feedback que
   motivar mudança. Sem print, não desenha.
2. **Desenho antes de código**, explicado ao Marcus e aprovado por ele.
3. **Sem IA** no motor.
4. Branch separada a partir da main; agente externo não funde nem publica.
   Piloto audita, prova no CI (verde no SHA exato) e funde. Dono único de
   cada conceito compartilhado; manual único, CI único.
5. Regressão com **entrada bruta real** (árvore+OCR dos pacotes) para cada
   defeito que o V3 promete matar — incluindo o formato exato `R$ 8.63`.
6. Backup verificado da versão publicada anterior antes de publicar;
   varredura de segredos/dados pessoais no diff (repo público).
7. Atualizar a tabela versão→motor em [README.md](README.md) na publicação.

## Status da implementação inicial (`v3-antigravity`, 31/12/2026)

Implementação inicial do Motor V3 criada em branch separada (`v3-antigravity`, a partir de `bd961f1`) **cobrindo tanto Uber quanto 99**, pronta para auditoria do Piloto e validação no CI:

- **Contrato único:** `config/regras_leitor_v3.json` espelhado em `RegrasV3.java` e `lib/services/motor_v3_regras.dart` (verificado por `test/motor_v3_paridade_test.dart`).
- **Módulos nativos V3 (fora do monólito):** `RegrasV3.java`, `OlhosV3.java` (Olho Uber e Olho 99 isolados, preservando 99 exclusiva sem botão do V1 e card dinâmico Uber/99), `PortaoColetaV3.java` (anti-throttle com retry garantido de 350 ms para árvore vazia/card desenhado), `ContadoresVersaoV3.java` (recongela base ao zerar + clamp `>= 0`), `PoliticaCofreFotosV3.java` (4 slots fechados: `oferta_uber`, `oferta_99`, `encerrada_suspeita`, `descarte_missao`; `<= 720 px`, JPEG q=55, `<= 60 KB`/foto, `<= 240 KB` total, sem expiração de 30 min) e `DetectorDerivaLayoutV3.java` (alerta após 5 falhas consecutivas por app).
- **Invariantes Dart V3:** `lib/services/motor_v3_invariantes.dart` — viagem com `km == 0` e valor cheio vai para Conferir (`km-viagem-ausente`), duplicidade de mesmo valor+app+janela com km divergente/ausente vai para Conferir (`suspeita-duplicidade`), `confirmada` com `valorFinalVisto > 0` é imutável mesmo com final menor, tabela compacta de 1 linha por `captureId` + alerta de deriva no pacote de feedback (preservando as linhas de contagem existentes).
- **Replay de rua sanitizado:** `test/fixtures/rua/casos_reais_v3.json` (`R$36,18`/`21.12 km`, `R$ 8.63` + `Est. R$2,78/km` + `+15%`, `R$ 13,90` com `R$ 1,91/km` e `por espera`, 99 exclusiva sem botão `R$54,89`, 99 `R$ 19,10` com base/parada/dinâmico, e missão `R$ 28,00` marcada **provisória até foto/árvore real**).
- **CI:** `flutter-quality.yml` inclui `v3-antigravity` e verificação anti-e-mail em `test/fixtures/rua/`; `build-apk.yml` confere `RegrasV3`, `OlhosV3`, `PortaoColetaV3` e `PoliticaCofreFotosV3` no `classes.dex`.
- **Pendências / limitações declaradas:** comparação histórica exata `v92 × v93` na detecção 99 (os sinais `card99SemBotao` já foram preservados em `RegrasV3`/`OlhosV3`), abertura do pacote do feedback 18, foto/árvore real da tela de missão `7/7 viagens` (filtro de missão segue provisório), e **prova de rua** (≥30 corridas, ≥3 dias, ≥95% completas, zero duplicadas, zero nomes).

## Auditoria independente e complemento (01/01/2027)

A auditoria do diff e o complemento em branch separada estão documentados em
[ AUDITORIA-V3-20270101.md ](AUDITORIA-V3-20270101.md). Reauditoria do head
`548a4a8` (01/01/2027): 0/11 Imediato fechados por inteiro — identidade
`captureId` pós-oferta era o núcleo. Correção dos Imediatos nesta branch:
`captureId` resolvido **no evento** (`resolverIdentidadeCiclo`: aceita/
embarque/andamento/encerrada/cancelada/espera com fase/idade/tipo checados,
intenção de aceite e encerrada-sem-card cunhadas e declaradas, radar/lista
nunca ligam aceite, sem fallback no executor); OCR consumido não remove a
ativa; `cancelada` é fase própria (reserva/agendamento cancelado nunca é
aceite; taxa de cancelamento é encerrada); `OlhosV3` decide oferta e ciclo
na classificação viva da coleta e na revalidação da foto; cofre com
metadado por slot, pacote exportando os 4 slots e foto
`encerrada_suspeita` escrita; candidatos OCR com exclusão por token e
só-card; retry do portão garantido (pendente satisfaz, janela mínima
reagenda); paridade Java×Dart×JSON executável no CI (vocabulário, frases,
categorias, tetos nomeados card 600/encerrada 2000); invariantes Dart
completas (sem captureId fora de Feitas, missão não escreve, confirmada
imutável, tabela com disparo/foto/ocr/pouso, OCR tardio km0 não promove).
**Não fundir/publicar sem reauditoria do SHA novo + CI verde no SHA exato
+ APK dex conferido.** Faltam ainda a árvore/foto real da missão 7/7
(filtro provisório) e a prova de rua (≥30/≥3 dias/≥95%/zero duplicadas/
zero nomes) — CI verde não é prova de rua.

## Critério de prova (rua)

O V3 só é "definitivo" depois da rua: **≥30 corridas, ≥3 dias, ≥95%
completas, zero duplicadas, zero nomes**, nos aparelhos dos testadores.
30 corridas é um dia de serviço; com 3 testadores, a prova é viável em
poucos dias. CI verde, suíte verde e build aprovado **não** são prova de
rua nem de aparelho — declarar limitação sem ser perguntado, sempre.

## Tabela prova → código → correção V3 (auditoria 31/12/2026)

Cada entrada do V3 amarrada à prova (feedback) e ao arquivo:linha que ela
corrige. Sem prova, não entra; sem linha, não se sabe o que corrigir.

| Prova | Código que falha | Correção V3 |
|---|---|---|
| id 16/17: missão R$28 como valor/destino | `leitura_parser.dart:345-381`, `:885-929`, `:1038-1086`; `leitura_filas.dart:4176`, `:4549-4551`; `LeitorDecisoes.java:213-227` | Missão/bônus/parabéns fora de valor e destino nas duas camadas; "você ganhou" de missão ≠ encerrada de corrida; regressão entrada bruta |
| id 16/17: 33 sem captureId, inversão | `CorridaAccessibilityService.java:1992-1999`/`:2083-2092`; `leitura_filas.dart:1933-1935`, `:2789-2805`; contador `leitura_servico.dart:486-502` | captureId nasce na aparição e atravessa aceite/andamento/encerrada/cancelamento; sem id inventado por evento; contador mesmo denominador e janela declarada |
| id 17: pacote sem foto | `CorridaAccessibilityService.java:569-573`, `:2035`, `:6014-6113` | Foto por captureId sem janela 30 min nem slot único; tela encerrada/missão também fotografável para prova; descarte guarda imagem com destino nomeado |
| id 16: card R$19,10 sem pouso | `:6055-6127` resgate; `:4697-4703` fecha capturas; `:4529` validade | Pouso ou destino nomeado sempre; aceite rápido não mata OCR em voo sem registrar; resumo disparo×foto×OCR×pouso no pacote |
| id 17: throttle 90 | `:1518-1557`, `:1630-1675`, `DetectorOferta.java:224-226`, `:1608-1627` | Card farejado em qualquer janela fura throttle; rechecagem com fila/retry garantido; motivo contado por subcausa |
| id 17: contadores negativos | `:512-550` sem clamp; `:315-364` zerar sem base | Zerar re-congela base; contador escopo versão/motor, nunca negativo |
| id 17: viagem 0 km cheio | `leitura_parser.dart:1584-1603`; `leitura_filas.dart:4506-4517`; `lancamento.dart:418-424` | Km zero/ausente + valor = conferir fora do bruto até completar |
| id 17: duplicado 16,21 km divergente; dedupe pós-pouso | `leitura_filas.dart:183-187`, `:1102-1104`, `:132-149`, `:527-534` | Mesmo valor+app+janela com km divergente = conferir; tombstone sem km no hash ou com tolerância; aceite pontua kmDestino |
| id 16: pendente vazio | `leitura_filas.dart:4118-4136`, `:4508-4513` | Pendente com motivo de nascimento e destino nomeado; sem valor/km não fecha |
| id 17: contadores 18=18, OCR 7+4→1 | `CorridaAccessibilityService.java:3840`/`:5106`/`:6045`/`:4894`; `leitura_servico.dart:373-381` | Contadores mesma unidade (aparição) ou rotulados por unidade; partição que fecha |
| id 13: dinâmico sem OCR | nativo `:936-949`/`:3482` × Dart `leitura_parser.dart:380-398` | Vocabulário único Dart×nativo; card com Aceitar nunca é tela ignorada |
| id 14: confirmada volta | `leitura_filas.dart:4453-4468`, `:4459-4462`, `:4596-4598` | Confirmada imutável de verdade: sem final visto também protege; final menor não reabre nem baixa |
| id 15: estado preso 90 min | `CorridaAccessibilityService.java:1351-1360`; `AtualizacaoAutomatica.java:355-368`; texto `atualizacao.dart:259-274` | Estado com expiração por evidência, texto honesto; manual nunca bloqueado (manter) |
| id 16: base/parada candidatos | `leitura_parser.dart:904`; `LeitorDecisoes.java:213-226` | Lista única de valores nomeados excluídos nas três vias (árvore/OCR/âncora) |
| id 13/15: formatos | `leitura_parser.dart:877-879` corrigido | Manter + regressão formato exato `R$ 8.63` com Est/km e +15% |

## Entradas da reconciliação verdade de rua 31/12/2026 (feedback 18)

Prova: rua Uber 15/R$ 344,47 + 99 4/R$ 155,78 = 19/R$ 500,25 + missão
R$ 56,00 separada; app Conferir 6/Feitas 13 às 23:11. Detalhe e
lacunas (Feitas sem lista; pacote 18 aberto sem imagem, abaixo) em
[HISTORICO-FEEDBACK.md](HISTORICO-FEEDBACK.md), seção feedback 18.
Entradas obrigatórias do V3, cada uma amarrada à prova de rua e ao
arquivo:linha já documentado (nenhuma linha nova sem conferir código):

1. **Identidade card→aceite→fecho única, sem fragmento.** Uma corrida
   real = um registro: 20:33 virou 2 registros e 20:03 virou 3 no V2.
   O captureId nasce na aparição do card e atravessa aceite,
   andamento e encerramento; fragmento sem identidade funde no dono
   ou fica "conferir" com motivo — nunca vira registro irmão.
   Corrige: `CorridaAccessibilityService.java:1992-1999` (id só na
   oferta), `:2083-2092` (aceite sem id), `leitura_filas.dart:1933-1935`
   (id inventado por evento).
2. **Valor + km + min do mesmo captureId.** Os três campos fecham da
   mesma captura; km de embarque/fragmento (0,3 km às 20:36) e km de
   estimativa de card (16,0 km às 19:40, real 11,84) nunca substituem
   o km da viagem, e valor perdido (19:40 R$ 0, real R$ 30,35) fica
   "conferir" editável fora do bruto, nunca fecha zerado em silêncio.
   Corrige: pendente sem valor/km `leitura_filas.dart:4118-4136`,
   fechamento `:4508-4513`; plausibilidade `leitura_parser.dart:1584-1603`.
3. **Missão nunca é corrida.** Texto de missão/bônus/parabéns fora de
   valor e de destino nas duas camadas — provado contra a rua
   (2 × R$ 28,00 de missão separados; V2 fechou ×2 como corrida).
   Corrige: `leitura_parser.dart:345-381`, `:885-929`, `:1038-1086`;
   `leitura_filas.dart:4176`; `LeitorDecisoes.java:213-227`.
4. **Duplicado de mesmo valor = conferir.** Mesmo valor + app + janela
   com km divergente ou sem km nasce "conferir", nunca fecha
   silencioso — provado contra a rua (R$ 16,21 real ×2 registros).
   Corrige: `leitura_filas.dart:183-187`, `:1102-1104`, tombstone
   `:132-149`/`:527-534`.
5. **Cancelada não registra.** Cancelamento (rua: 15:49, R$ 0,00) não
   cria registro nem fragmento; se nasceu pendente antes, morre com
   motivo nomeado. Corrige: cancelamento sem captureId
   `CorridaAccessibilityService.java:2789-2805`/`:2956-2972`
   (já documentado no id 16).

## Proposta GPT 31/12 — aguardando aprovação Marcus

> Registrada em 31/12/2026 23:40, colada pelo Marcus no canal. Executor GPT
> sob o Piloto (maestro), desenho antes de qualquer código, nenhum arquivo
> de código alterado. Base lida: `docs/motores/` (README, MOTOR-V1, MOTOR-V2,
> MOTOR-V3, HISTORICO-FEEDBACK). Honestidade declarada pelo GPT: clone raso
> (`--depth 1`), comparação linha a linha v92 (V1) × v93 (V2) do olho 99 é
> **verificação obrigatória pré-código**, não fato medido.
> **Status: aguardando aprovação do Marcus — não aprovada por esta
> documentação.**

### Princípio

V3 é fusão cirúrgica V1 (até v92) + V2 (v93), fechando buracos provados
pelos feedbacks 13–18 no pacote e contra a verdade de rua. Ideia central:
**um evento de tela nunca decide dinheiro nem cria corrida sozinho** — alimenta
máquina de ciclo de vida por `captureId`, dois olhos isolados por app, um
cérebro de dinheiro, promoção só com evidência positiva e **destino nomeado**
para todo card, foto e transição. Conformidade declarada: sem IA no leitor
(determinístico, OCR local), somente leitura, valor nasce no card e confirma
só no aceite (Radar/`Selecionar` e lista 99/`Escolher` nunca registram;
agendada só no embarque), privacidade por descarte (só bairro/cidade/UF),
coleta obrigatória invisível + feedback 1 toque com logs zerados 10 s depois
(falha de envio não zera), multiusuário leve/fluido, entrega desenho aprovado
→ branch → auditoria Piloto → CI verde SHA exato → merge Piloto → rua
(≥30 corridas, ≥3 dias, ≥95%, zero duplicadas, zero nomes).

### O que vem do V1 / do V2 / o que morre (proposta)

- **Do V1:** detecção card 99 (transplante condicional, comparada lado a lado
  contra olho 99 V2 na tag v92; entra o que provar maior detecção/pouso) e
  comportamentos provados em entrada bruta (card completo fechando certo,
  encadeada perto/longe, agendada no embarque, Radar/lista sem registro,
  fail-closed contra total do dia, gêmeos mesmo valor, endereço→bairro).
- **Do V2:** dois olhos + cérebro único; `captureId` ponta a ponta (agora de
  fato em todas as etapas); coleta obrigatória sem gate silencioso + OCR
  ancorado e formatos reais; aceite confirma nunca cria, repetido idempotente,
  confirmada final; diagnóstico invisível 1 toque; manual de atualizar nunca
  bloqueado (id 15) e favoritos/recentes Orçamento (v93).
- **Morre do V1:** pipeline único Uber+99, identidade perdida/imagem solta
  (id 13), gate silencioso/sniff bloqueando OCR (id 13: 25/26 `ocr=0`),
  diagnóstico verboso com toggle, testes com cenário já classificado.
- **Morre do V2:** `captureId` só na oferta/inventado no Dart (ids 16–18),
  janela 30 min/slot único de foto (id 17), contadores sem escopo de versão
  (id 17: −1.040), throttle engolindo card (id 17: 90), exclusão
  missão/base/parada incompleta por linha (ids 16–18), fechar 0 km cheio e
  trava de confirmada furada (ids 14/17), olho 99 novo se perder o comparativo.

### Peça a peça (proposta)

1. **Envelope de identidade:** `captureId` criado só pelo nativo na primeira
   aparição; `captureId`+`app`+`versaoCodigo`+`motor`+`etapa`
   (disparo|foto|ocr|pouso|aceite|andamento|encerrada|cancelada|descarte)
   em todos os eventos. Aceite sem id vincula ao card aberto compatível ou
   espera curta sem fragmento; cancelamento carrega id do alvo ou fica
   `cancelamento-sem-alvo`, nunca cria registro; nenhuma corrida sem
   `captureId`/destino (legado pré-V3 com tag `legado-sem-captureId`, fora
   dos contadores V3).
2. **Portão de coleta anti-throttle:** cota/throttle/fila separados por app;
   card fura throttle — inclusive árvore vazia em folha de rodapé (99/Radar)
   — ou retry garantido (1 tentativa curta, subcausa contada). Card com
   CTA/selo de oferta nunca é "tela ignorada" por dinâmico/+15%; vocabulário
   de exclusão único espelhado Java×Dart. Foto na janela do `captureId` nas
   duas polaridades; aceite rápido não mata OCR em voo sem desfecho logado.
3. **Dois olhos:** Uber exclusiva/Radar/Reserva/dinâmico/formatos com ponto e
   sem espaço; 99 exclusiva escura sem botão Aceitar/lista `Escolher`/
   dinâmico/vírgula. Gate pré-código: matriz v92×v93 dos sinais 99,
   transplantar vencedores mantendo isolamento e `captureId` do V2.
4. **Filtro único de exclusões:** lista/regra única árvore+OCR nativo+Dart.
   Missão/bônus/campanha (`missão`, `parabéns`, `bônus`, `ganhos garantidos`,
   `campanha`, `X/Y viagens`) desarma `encerradaForte` mesmo com "você
   ganhou"; tela classificada `promocao/missao`, nunca valor/destino.
   Parcelas nomeadas (R$/km, tarifa base, dinâmica-parcela, taxa de
   parada/espera, total do dia etc.) nunca candidatas a valor principal.
   Regra por token/região, não linha inteira (ressalva id 15).
5. **Cérebro único e ciclo de vida:** estados `candidato`,
   `aguardando_aceite`, `em_andamento` (nunca fragmento; sem card aguarda
   graça ou nasce `pendente-sem-card` com motivo), `encerrada_conferir`,
   `confirmada` (final imutável), `descartada`/`cancelada`/`expirada` com
   motivo. Valor/km/duração fecham do mesmo `captureId`; embarque/estimativa
   nunca sobrescrevem km real; `kmViagem==0`/ausente + valor cheio sempre
   `encerrada_conferir`; pendente sem valor/km nunca fecha completa. Mesmo
   app+valor+janela com km divergente/ausente → `conferir`
   (`suspeita-duplicidade`); tombstone app+valor+janela+tolerância km; aceite
   pontua `kmDestino`. Confirmada imutável mesmo sem `valorFinalVisto`,
   final menor ou ≤3×; `valorFinalVisto` não sobrescrito após confirmação.
   "Em corrida" expira por evidência; manual sempre liberado.
6. **Cofre diagnóstico e contadores:** fotos por `captureId` sem janela
   30 min/slot único — buffer circular local por quantidade/tamanho
   (oferta, encerrada suspeita, missão/descarte), local até o toque, limite
   200.000 chars do pacote com redução. Contadores escopo versão/motor,
   nunca negativos: base congelada por versão, `zerarContadores` recongela
   base junto, clamp `>=0` com flag. Unidade única `captureId` no funil com
   4 etapas (disparo→foto→ocr→pouso/destino); tentativas/retries em campo
   separado rotulado (`tentativas_ocr`).

### Tabela prova → código → correção (proposta GPT)

| Prova | Onde falha hoje | Correção V3 proposta |
|---|---|---|
| ids 16–18 missão R$ 28 ×2 | `leitura_parser.dart:345-381`,`:885-929`,`:1038-1086`; `leitura_filas.dart:4176`,`:4549-4551`; `CorridaAccessibilityService.java:890-893`,`:3306-3338`; `LeitorDecisoes.java:213-227` | Filtro único missão/bônus/parabéns/`X/Y` nas 3 vias; "você ganhou" de missão ≠ encerrada forte; regressão entrada bruta |
| ids 16–18 captureId ausente/invertido, fragmentação | `CorridaAccessibilityService.java:1992-1999`,`:2083-2092`,`:2789-2805`,`:2956-2972`; `leitura_filas.dart:1933-1935`; `leitura_servico.dart:486-502` | Envelope só nativo na aparição até aceite/encerrada/cancelada; proibido inventar id no Dart; cancelamento não cria registro |
| id 17 pacote sem foto | `CorridaAccessibilityService.java:569-573`,`:2035`,`:6014-6113`; `feedback_central.dart:101-118` | Buffer circular por captureId sem expirar 30 min; fotografa oferta/encerrada suspeita/descarte |
| id 16 card 99 R$ 19,10 sem pouso | `CorridaAccessibilityService.java:6055-6127`,`:4697-4703`,`:4529` | Destino nomeado obrigatório; aceite rápido não mata OCR sem log |
| id 17 throttle 90/290 | `CorridaAccessibilityService.java:1518-1557`,`:1608-1627`,`:1630-1675`; `DetectorOferta.java:224-226` | Card farejado fura throttle ou retry garantido com subcausa |
| id 17 contadores negativos | `CorridaAccessibilityService.java:315-364`,`:512-550`; `leitura_servico.dart:1129-1138` | Zerar recongela base; escopo versão/motor; clamp |
| ids 17/18 0 km cheio, km trocado | `leitura_parser.dart:1584-1603`; `leitura_filas.dart:4506-4517`; `lancamento.dart:418-424` | 0 km → conferir fora do bruto; 3 campos mesmo captureId |
| ids 17/18 duplicado R$ 16,21 | `leitura_filas.dart:132-149`,`:183-187`,`:527-534`,`:1102-1104`,`:3393-3407` | Mesmo app+valor+janela km divergente → conferir; tombstone tolerância; kmDestino |
| ids 16/18 pendente vazio | `leitura_filas.dart:4118-4136`,`:4508-4513`,`:4833-4836` | Motivo+destino nomeados; sem valor/km nunca completa |
| id 17 unidades diferentes 18=18 | `CorridaAccessibilityService.java:3840`,`:4894`,`:5106`,`:6045`; `leitura_filas.dart:2420`; `leitura_servico.dart:373-381` | Unidade captureId; tentativas em campo separado |
| id 13 dinâmico morto no gate nativo | `CorridaAccessibilityService.java:936-949`,`:3482`,`:3518-3558` × `leitura_parser.dart:380-398` | Vocabulário único; CTA nunca "tela ignorada" |
| id 14 confirmada voltando | `leitura_filas.dart:4453-4468`,`:4459-4462`,`:4596-4598` | Confirmada imutável com/sem valorFinalVisto |
| id 15 "em corrida" preso 90 min | `CorridaAccessibilityService.java:1351-1360`; `AtualizacaoAutomatica.java:129`,`:355-368`; `atualizacao.dart:259-274` | Expiração por evidência; texto honesto; manual liberado |
| id 16 base/parada candidatos | `leitura_parser.dart:904`,`:1011-1015`,`:1231-1236`; `LeitorDecisoes.java:213-226` | Exclusão unificada por token/rótulo |
| ids 13/15 formatos reais | `leitura_parser.dart:877-879`,`:1126`,`:309-312`; nativo `:955-964` | Manter + regressão exata `R$ 8.63`+`Est. R$2,78/km`+`+15%` |

### Riscos e trade-offs (proposta)

Buffer de fotos sem 30 min → disco/pacote: teto quantidade (4–6 miniaturas
comprimidas, FIFO), declarar se imagem não couber nos 200.000 chars. Card
furando throttle → bateria/fluidez: só sinal de card/folha vazia + 1 retry +
teto por app. Filtro missão amplo → esconder corrida real: bloquear por
conjunção (`parabéns`/`missão`/`X/Y`), nunca "bônus"/"ganhou" solto;
regressões positivas (dinâmico/Uber Pro) e negativas (missão R$ 28). Exigir
km>0 → mais `Conferir`: trade-off consciente, melhor conferir que fechar
errado no bruto. Comparativo 99 v92×v93 antes do código, registrado no PR.
Risco de termos das plataformas baixo, não zero, inalterado (100% passivo).

### Lacunas e o que só a rua prova (proposta)

Lacunas: pacote feedback 18 confirmar fragmentação noturna, origem do
fragmento R$ 5,00, lista das 13 Feitas e R$ 18,40 × R$ 18,70; comparativo
v92×v93 com histórico completo; evidência visual da tela de missão real
(`7/7 viagens`) para calibrar exclusão. Só a rua prova: OCR real
sol/tema/aparelhos, throttle/foco/`takeScreenshot()` com Uber+99 abertas,
notificação app fechado pós-update/reinício, taxa de `Conferir` confortável.
Critério definitivo: ≥30 corridas, ≥3 dias, ≥95% completas, zero
duplicadas, zero nomes.

### Ordem de execução sugerida (após aprovação Marcus)

1. Abrir pacote feedback 18 e anexar achados pendentes.
2. Branch separada (ex. `feat/motor-v3`) da main com histórico completo;
   diff detecção 99 v92×v93.
3. Blocos auditáveis: A captureId+contadores+unidade única; B buffer fotos+
   destino nomeado; C filtro exclusões+vocabulário único; D anti-throttle+
   transplante 99; E cérebro único (0 km, duplicidade, confirmada imutável,
   cancelamento sem registro).
4. Regressão entradas brutas reais (`R$ 8.63`, `R$36,18`/`21.12 km`, missão
   R$ 28, card 99 R$ 19,10, duplicado R$ 16,21, fragmentação noite).
5. Piloto audita, verifica APK por dentro, CI verde SHA exato, merge,
   atualiza índice dos motores e MANUAL.

**Aguardando aprovação ou ajustes do Marcus e do Piloto. Nada aqui está
aprovado nem implementado por este registro.**

### Ajustes Piloto aceitos pelo GPT (31/12, pós-proposta)

1. **Intenção de aceite fora de tudo:** intenção de aceite fica fora de
   qualquer registro até evidência; `encerrada-sem-card` só nasce no fim do
   ciclo, nunca fragmento no meio.
2. **Buffer de fotos dimensionado:** 4 fotos em slots 2+1+1, ≤720 px,
   JPEG qualidade 55, ≤60 KB cada / 240 KB total; apaga 10 s após envio
   confirmado; declarado na tela Conta (coleta visível ao motorista).
3. **Missão provisória:** filtro de missão é provisório até existir fixture
   da tela real de missão/bônus para calibrar a conjunção de exclusão.

### Blindagens estruturais GPT 23:44

1. **Fonte única de regras Java↔Dart** com teste de paridade no CI —
   vocabulário/exclusões não divergem entre nativo e Dart.
2. **Fatiar monólitos** em módulos nomeados:
   `CorridaAccessibilityService` (6.014 linhas), `leitura_filas` (5.277),
   parser (1.675), serviço (1.527).
3. **Replay de rua:** fixtures sanitizadas; cada feedback vira fixture;
   merge só com 100% do histórico passando.
4. **5 invariantes antes de gravar** qualquer registro (checagem prévia
   obrigatória no cérebro de dinheiro).
5. **Linha do tempo compacta** no pacote: 1 linha por `captureId`.
6. **Alerta de deriva de layout** quando card/tela mudar de forma.
7. **Gate de publicação no CI:** dex presente, paridade Java↔Dart, fixtures
   de replay e privacidade — sem os quatro, não publica.

**Status segue: aguardando aprovação do Marcus. Ele disse que não aprova
ainda e quer mexer no desenho. Nada aprovado nem implementado.**

## Entradas do pacote do feedback 18 (aberto, sem imagem)

Prova: pacote 23:12, 2.383 linhas, sem imagem ≤30 min pela segunda vez
seguida; detalhe no id 18 do
[HISTORICO-FEEDBACK.md](HISTORICO-FEEDBACK.md). Entradas obrigatórias,
amarradas ao arquivo:linha já documentado:

1. **Foto sem janela de 30 min, de novo.** Ids 17 e 18 chegaram sem
   prova visual no fim do dia. Buffer por captureId com teto por
   quantidade/tamanho, nunca por relógio. Corrige:
   `CorridaAccessibilityService.java:569-573`, `:2035`, `:6014-6113`;
   `lib/services/feedback_central.dart:101-118`.
2. **Contador nunca negativo e funil em uma unidade.** Aceites −67 e
   sem captura 162 > OCR disparado 120 > com valor 60 não descrevem
   rua nenhuma. Escopo por versão/motor, base recongelada ao zerar,
   clamp ≥0 e mesma unidade (captureId) em disparo→foto→OCR→pouso.
   Corrige: `CorridaAccessibilityService.java:512-550`, `:315-364`,
   `:3840`, `:4894`, `:5106`, `:6045`;
   `lib/services/leitura_servico.dart:1129-1138`.
3. **captureId em 100% dos registros, com transição e pouso.** 18 ids
   zerados e 33 corridas sem id fecham o dia: identidade que não
   carrega registro não é identidade. Corrige:
   `CorridaAccessibilityService.java:1992-1999`, `:2083-2092`;
   `leitura_filas.dart:1933-1935`.
4. **Valor presente fecha ou vira conferir com motivo — nunca
   pendente mudo.** R$ 32,80/13,2 km e R$ 24,98 pendentes com valor, e
   último destino `ocr-conferir-sem-discriminador`: descarte de valor
   achado exige motivo nomeado e destino visível. Corrige:
   `leitura_filas.dart:4118-4136`, `:4508-4513`.
5. **Duplicado mesmo valor/km = conferir.** R$ 31,99/13,2 km ×2 com
   captures diferentes não fecha duas vezes em silêncio. Corrige:
   `leitura_filas.dart:183-187`, `:1102-1104`, tombstone
   `:132-149`/`:527-534`.
6. **Log de falha carrega valor/km/captureId.** 16 registros da noite
   sem valor/km não explicam fragmentação nenhuma; linha de falha sem
   o dado da corrida é ruído. Pacote traz 1 linha por captureId com
   disparo/foto/OCR/valor/km/destino.

## Feedback 19 — primeiro retorno de rua do V3 publicado (v94)

Id 19, 01/01/2027 15:33, v94/1.87.1, relato vazio; detalhe no
[HISTORICO-FEEDBACK.md](HISTORICO-FEEDBACK.md). Print: Conferir (7),
todos R$ 0,00 aguardando valor, 6/7 com km/min e 5/7 com bairro/cidade.

- **Avanço provado:** registro nasce, fica em Conferir e não contamina
  o bruto com valor inventado.
- **Falha provada no resultado:** valor capturado 0/7 no print; um
  provável fragmento Uber às 14:50 (0,4 km e 0,1 km no mesmo minuto) e
  um registro 99 sem km/min/bairro.
- **Pacote aberto (complemento):** 11.328 eventos, 122 cards, OCR
  disparado 119, OCR com valor 53, valor do card 0, valor da tela 0,
  22 captureIds com 0 transições no log, cofre de fotos 4/4. O OCR
  reconhece dinheiro (53) e nenhum valor casa com registro (0/0):
  quebra entre OCR nativo e casamento Dart, provada pelos contadores
  de pouso que só sobem em `leitura_filas.dart:2430-2431` e
  `:4211-4217`, enquanto `contOfertaOcrValor` sobe antes do
  discriminador em `CorridaAccessibilityService.java:6744`.
  Repartição dos 53 por destino segue hipótese sem `pouso=` por
  captura no extrato. Detalhe e correções exigidas no histórico.
- **Portão de rua segue aberto:** 7 conferir sem valor não contam como
  corridas completas para o critério ≥30 corridas/≥3 dias/≥95%.
