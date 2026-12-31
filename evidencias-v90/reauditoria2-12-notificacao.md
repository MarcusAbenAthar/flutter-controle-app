# Reauditoria 2 — item 12: notificação consome decisão Dart

Cenário GPT: `projecaoAprovada` aprovava se aberta, sem
aceiteMs>0 nem exclusiva; `aoVerFaseForte` marcava todas as
capturas abertas; nativo não consumia decisão do motor Dart.

Correção:
- Java `projecaoAprovada`: exige aceiteMs>0 (>= captura) e
  exclusiva provada; aberta sozinha não aprova.
- `aoVerFaseForte`: aceite só marca a captura ativa do pacote;
  `avisarSeCorrida` marca só a captura do snapshot.
- Decisão Dart: `deveAvisarAnotada` exige inicioMs>0 +
  cycleId/captureId reais; `decidirAvisoAnotada` exige
  aceiteMs>0. O canal `notificarAnotada` só posta consumindo
  decisoes Dart válidas (captureId+cycleId+aceiteMs, validadas
  em `LeitorDecisoes.decisaoDartAprovada`) e grava os captureIds
  aprovados; nativo (`avisarSeCorrida`/`corrigirAvisoSemValor`)
  só projeta captureId aprovado pelo Dart. Exceção única:
  botão de teste explícito da tela Conta (`teste: true`).

Prova: grupo 12 do teste novo; Java `projecaoAbertaSemAceite-
NaoAprova` e `decisaoDartExigeIdentidadeEAceite` no CI.
Limitação: heads-up imediato na rua agora espera a drenagem
Dart aprovar (mesmo ID); aparelho/rua não provados.
