# Reauditoria 2 — item 8: identidade estrutural do card

Cenário GPT: vários cards usavam `segmentosComValor.first` como
referência; aceite não identificava qual card foi aceito.

Correção: tela com >=2 segmentos delimitados vira leituras
segmentadas independentes (`cardsSegmentados`, captureId
`-segN`), um retrato por segmento; a leitura principal não
herda valor/categoria/destino/km de nenhum segmento. Aceite
casa por identidade (destino/categoria/valor/captura) ou recusa
por margem — nunca o primeiro por posição.

Prova: grupo 8 do teste novo (aceite com destino casa o segundo
segmento Comfort; sem identidade, ambíguo e dois pendentes);
teste de dois cards da reauditoria 1 reescrito.
