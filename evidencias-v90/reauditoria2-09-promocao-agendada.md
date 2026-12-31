# Reauditoria 2 — item 9: promoção agendada

Cenário GPT: promoção pontuava `100 - distância temporal` com
`temValor: true` sem identidade; única agendada na janela
promovia pelo relógio.

Correção: tempo só filtra janela e penaliza; pontos nascem da
identidade (`_pontuarAgendada` com flag forte: captura, horário
exato, destino, embarque ou valor exato; categoria sozinha e
horário perto pontuam, não são identidade). Promoção, aceite de
agendada e compromisso existente usam `temValor = forte`.

Prova: grupo 9 do teste novo (única agendada + embarque sem
identidade não promove, `agendada-ambigua`; com destino
promove). T17/v61 ganharam destino na fixture legítima.
