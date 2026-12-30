# Análise profunda — feedback v90 30/12 19:08 (id 10)

Ordem de Marcus 19:14: abrir, análise profunda, NÃO alterar nada.
Nada alterado: sem código, sem commit, sem publicação, ponteiro intacto.

## O que foi aberto

- Feedback id 10, 2026-12-30 19:08:38 America/Sao_Paulo, versão
  1.84.0 (90), Xiaomi Android 15, relato vazio, grupo v90-2e64b303.
- Limitação declarada: a vigia lê só o aviso, por desenho aprovado —
  o pacote diagnóstico completo não vem por ela; leitura do pacote
  exige o painel Supabase (navegador do Marcus). Sem o pacote, não
  afirmo qual furo abaixo é o sintoma exato deste feedback. A análise
  cruzou código main 7f0bfb9, auditorias de hoje e o veredito do GPT.

## O que escapou na auditoria — causa de desenho

Os testes constroem o cenário já classificado (tipoOferta manual)
em vez de passar pelo parser/OCR que produz a classificação. Três
furos sozinhos explicam "não funciona como deveria" com 967 verdes:

1. **Casamento retroativo é porta dos fundos.** selecionarCorridaParaCardAtrasado
   (leitura_filas.dart:656-690) casa por proximidade temporal, sem
   piso, margem, tipo ou ambiguidade. Aceite ambíguo recusado pela
   regra nova pode receber depois o valor do card recusado via OCR
   atrasado. Card da encadeada visto 60s depois do aceite também casa.
2. **exclusiva é classificação por ausência.** Parser e Java marcam
   exclusiva quando falta marcador de lista/radar (leitura_parser.dart:589-605;
   CorridaAccessibilityService.java:2711-2748), mas sequenciaImediata
   trata exclusiva como prova de substituição e dispensa a margem.
   Lista cujo OCR perde o botão Escolher vira exclusiva.
3. **Mesmo card relido após 60s vira dois candidatos.** Dedupe de
   identidade só até 60s (leitura_filas.dart:385-435); relido aos 65s
   nasce retrato idêntico, margem 0, aceite-ambiguo, valor perdido.

## Outros furos provados no código

4. Andamento confirma card recusado/encadeado e fecha a anterior;
   janela 30 min, remoção de card velho só em fase aceita.
5. Placeholder sem valor bypassa piso/margem e pode descartar o
   card real (leitura_filas.dart:536).
6. OCR 99 depende do id broad_order_container; árvore vazia sem ele
   não fotografa. Só primeira janela por pacote tenta OCR. Qualquer
   R$ residual na árvore bloqueia a foto.
7. Foto OCR não revalida ser o mesmo card; valor pode ser atribuído
   ao ciclo anterior. Falha de captura sem retry; assinatura marcada
   antes do sucesso bloqueia recaptura por 3,5s.
8. Lista mistura tempo de cards diferentes; extracaoAmbigua calculada
   e nunca consumida; destino não pontua no casamento.
9. Botão Aceitar com valor pode virar agendada e nunca casar.
10. cycleId de 16 bits colide em centenas de ciclos; resumoCiclos
    funde ciclos distintos no pacote.
11. Reprocessamento após falha ressuscita retrato consumido; nota não
    persiste no card pendente, restart apaga evidência de desempate.
12. Notificação nativa decide sozinha por tempo+categoria, pode
    anunciar valor de card recusado mesmo com Dart recusando.
13. Imagem do feedback sem vínculo com o ciclo; truncamento corta o
    fim do log, onde mora o mais recente.

## Checklist

- [x] Feedback id 10 aberto e identificado
- [x] Código main cruzado, furos com arquivo:linha
- [x] Nada alterado
- [ ] Pacote completo lido no painel Supabase (navegador)
- [ ] Correção — só com ordem de Marcus, desenho antes de código

## Pedido ao auditor externo (GPT) — 30/12 19:30

Análise profunda e independente dos 13 furos acima, cruzando com o
código da main. Para cada furo: confirmar ou refutar com arquivo:linha,
gravidade, e se explica sintoma de rua. Depois: desenho de correção
antes de código — causa raiz, não remendo; sem complicar além do
necessário; regra do dono intacta (valor nasce no card, confirma só
no aceite; Radar/Escolher nunca registram sozinhos; reajuste sem
excesso provado fica fora do bruto confirmado; sem nome de passageiro
nem endereço completo gravados; leitor somente leitura, nunca toca
nos apps).

Limites: sem merge na main, sem publicação, sem mexer no ponteiro de
atualização. Se codar, branch própria a partir da main, com testes que
passem pelo parser/OCR real (não cenário já classificado), CI verde
provado e relatório de limitações. Piloto é o administrador de merge.
