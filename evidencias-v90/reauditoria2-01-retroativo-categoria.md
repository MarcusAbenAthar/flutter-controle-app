# Reauditoria 2 — item 1: categoria sozinha no retroativo

Cenário GPT: categoria igual aprovava candidato único
retroativo; teste validava essa identidade fraca.

Correção: identidade retroativa = captureId igual ou >=2
evidências independentes (destino/embarque/km/valor); categoria
é apoio (+30), nunca identidade sozinha.

Prova: grupo 1 do teste novo; reauditoria-01 reescrito
(categoria sozinha recusa, categoria+destino+embarque aplica);
T01/T23 com destino+embarque na fixture legítima; helper
`selecionarCorridaParaCardAtrasado` categoria-sozinha = null.
Custo declarado: OCR 99 sem destino/embarque comparável fica
pendente editável em vez de aplicar no chute.
