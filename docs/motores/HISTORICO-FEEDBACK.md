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
| 16 | 31/12/2026 15:38 | v93 (1.87.0) / **V2** | Xiaomi Android 15 | Relato vazio; motor novo falhou também no primeiro dia | **Análise do pacote em andamento — causa pendente, não inventar** | Aberto; evidência de entrada do V3 |

## Lacunas declaradas

- Ids 6–9: nenhum registro encontrado nas fontes consultadas (memória do
  projeto, manual, checklist). Se existirem na caixa central, nunca foram
  triados/registrados — marcar como lacuna, não preencher de memória.
- Id 3: só consta a leitura dos contadores; relato, versão e desfecho não
  registrados.
- Pacotes completos (com imagem) foram abertos nos ids 13, 14 (sem imagem),
  15 e 16 (em análise). Nos demais, a evidência é o relato/contadores da
  época.
- Feedback de fim de dia de 31/12/2026 (V2 rodando o dia todo) ainda vai
  chegar e entra nesta tabela antes do desenho do V3 fechar.
