# Motor V1 — o motor antigo (até v92 / 1.86.0)

## O que era

Motor evolutivo, construído e remendado ao longo de dezenas de versões
(v19–v92) sobre um pipeline único para Uber e 99:

- **Nativo (Java, acessibilidade)**: serviço de acessibilidade somente leitura
  observa janelas dos apps Uber/99, fareja card de oferta, coleta a árvore de
  acessibilidade e, quando o valor não está provado na árvore, fotografa a
  tela e roda OCR. Fila persistente nativa drenada pelo Dart.
- **Dart**: parser classifica a tela (oferta exclusiva/radar/lista/agendada,
  aceita, andamento, encerrada), extrai valor/km/tempo/bairros e casa card ×
  aceite num motor de casamento pontuado; confirma dinheiro, reajuste,
  cancelamento e fechamento.
- Diagnóstico visível e verboso na aba Conta, depurador de tela opt-in
  (ligado/desligado pelo usuário), botões de gerar/compartilhar/salvar log.

Código: tags `v91` (1.85.0) e `v92` (1.86.0) são o estado final do V1.
A v92 já traz a correção do feedback 13 (fusão fragmento×card, OCR tardio
pelo captureId) sobre a base do V1.

## O que funcionava (não jogar fora)

- **Detecção do card da 99 funcionava** no motor antigo (relato do Marcus,
  31/12/2026). Hipótese dele para o V3: transplantar a detecção/dados do
  card 99 do V1 para o motor novo pode fechar a 99. Comparação olho 99 novo
  × detecção antiga é pauta explícita do V3 — transplantar o que provou
  funcionar, sem trazer os defeitos junto.
- Card completo → aceite → andamento → encerrada com valor fechava certo
  (reproduzido em entrada bruta na investigação de 31/12).
- Encadeada perto/longe do destino, agendada com promoção no embarque,
  Radar/lista sem aceite não registrando: comportamentos corretos provados.
- Fail-closed em vários pontos: gêmeos de mesmo valor não herdavam, total do
  dia não nascia como valor, endereço completo reduzia a bairro, nome não
  vazava.

## Defeitos provados (com referência de feedback)

Detalhe sanitizado em [HISTORICO-FEEDBACK.md](HISTORICO-FEEDBACK.md).

- **Ausência de coleta** (feedback 13, v91): OCR simplesmente não rodava na
  janela do card (25 de 26 ciclos com `ocr=0`, sem teto/throttle) e a árvore
  tinha valor e km que ninguém extraía (`R$36,18` sem espaço, `21.12 km`
  com ponto). Valor capturado do card = 0 no diagnóstico mesmo com OCR
  achando valor em 5 de 6 disparos — descarte sem discriminador.
- **Fragmentação** (feedback 13): aceite antes do card criava fragmento só de
  embarque; card sem valor pousando depois confirmava como corrida nova
  porque valor zero dos dois lados não dá identidade. Dois registros R$ 0.
- **Identidade quebrada**: a imagem guardada no pacote do feedback 13 era de
  **outra corrida** — imagem solta, sem amarra com o card que a gerou.
  Pacote sem captureId/ciclos/pousos: observabilidade insuficiente para
  reconstruir a captura.
- **Aceite repetido cancelava corrida boa** e criava rascunho vazio
  (investigação 31/12, furos F1–F11 no Dart e A1–A7/B1–B9 no nativo:
  radar envenenando exclusiva, agendada cancelada viva, OCR pós-encerrada
  preso fora do bruto, sniff bloqueando OCR, vocabulários "Aceitar"
  divergentes, notificação com app fechado morta por decisão circular,
  total do dia podendo entrar como valor).
- **Confirmação ressuscitando** (feedback 14, v91): última corrida voltando
  para confirmação repetidas vezes; pacote sem foto e sem evento que mostre
  a volta — 3 corridas fechadas com "reajuste a confirmar" são a leitura
  mais provável.
- **Estado "em corrida" preso recusando atualizar** (feedback 15, v91):
  encerramento forte seguido de evento/OCR e relato de atualização recusada —
  resíduo de estado após encerramento (inferência; o pacote não tinha campo
  técnico do estado).
- **Divergência inversa** (30/12, v90): registros a mais e valor absurdo
  (total do dia entrando como valor de corrida) em aparelho de testador.
- Testes montavam cenário já classificado, sem parser/OCR reais — verde no
  CI e falhando na rua (feedback 10–12, v90).

## Por que foi substituído

Correção sobre correção andando em círculos: cada remendo fechava um caso e
o defeito de fundo — identidade que se perde entre captura, classificação,
fila, aceite e registro — continuava. O desenho do V2 nasceu da prova visual
desses pacotes, não de preferência estética.
