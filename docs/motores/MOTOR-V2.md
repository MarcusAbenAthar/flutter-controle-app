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
