# Reauditoria 2 — item 4: andamento único sem identidade

Cenário GPT: um único rascunho aberto recebia o andamento sem
captureId/categoria/destino comparáveis.

Correção: andamento sempre pontua identidade forte (captura ou
>=2 evidências destino/embarque/valor/km; categoria sozinha não
é identidade), mesmo com único aberto. Sem identidade e com
aberto: falha nomeada `andamento-sem-identidade`, não associa,
não duplica, card pendente fica. Exceções declaradas, sem
dinheiro: continuidade de sessão no mesmo lote (aceita/
andamento imediatamente anterior, sem oferta interveniente) e
sinal fraco (km/h), que nunca confirma valor — andamento só
confirma card do próprio alvo por identidade (gate existente).

Prova: grupo 4 do teste novo (único aberto sem identidade e
categoria-sozinha recusados); T09 e reauditoria-04 atualizados;
v55/v59/v21/v14 (sequências reais) seguem verdes.
