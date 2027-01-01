# Base de fotos reais do leitor — instruções para o GPT

Você vai usar esta base para testar/iterar o leitor de cards (OCR + parser)
do controle-app / Fênix. Leia inteiro antes de codar.

## O que tem aqui

- `labels.jsonl` — 1 registro por foto, com o esperado (ground truth).
- `imagens-sanitizadas/*.jpg.b64` — fotos reais em base64 (decodifique: `base64 -d arquivo.jpg.b64 > arquivo.jpg`, confira sha256 do label) de feedback, nome/rua/número
  mascarados, bairro/cidade/UF mantidos, EXIF removido.
- `schema-labels.json` — schema de cada registro.
- `ferramentas/validar.py` — confere labels × arquivos × sha256.
- `ferramentas/avaliar.py` — modelo de avaliação: recebe suas extrações
  em JSONL e pontua contra os labels.
- `INVENTARIO.md` — cobertura atual e lacunas.
- `supabase-schema-preparado.sql` + `supabase-inserts.sql` — schema privado
  preparado, NÃO aplicado. Não aplique sem ordem do Marcus.

Estado em 2027-01-01: **3 fotos rotuladas na base**. Nos pacotes de
feedback do Supabase existem 7 fotos embutidas, 6 distintas (ids 10, 11=12,
13, 15, 16, 19); faltam extrair localmente as dos ids 10, 11 e 19.
Não invente foto nem label: foto sem extração local não entra.

## Regras invioláveis

1. **Privacidade:** nunca nome de passageiro, rua ou número — nem na foto,
   nem no label, nem em log, fixture ou commit. Bairro/cidade/UF podem.
   Publicada no repo por ordem do Marcus em 2027-01-01, somente sanitizada.
2. **Sem IA no leitor:** a base é regressão determinística de OCR/parser,
   não treino de modelo. Não proponha modelo de ML para ler card.
3. **Valor nasce no card, confirma só no aceite.** Radar/"Selecionar" e
   lista da 99/"Escolher" nunca registram sozinhos.
4. **Nunca inventar valor:** se o OCR/parser não tem certeza, o destino é
   Conferir provisório com motivo nomeado — nunca R$ 0,00 silencioso,
   nunca chute.
5. Cada foto nova que entrar: mascarar, rotular, rodar `validar.py`,
   registrar no inventário. Split `regressao` até haver volume (~30).

## Como testar (iteração)

Para cada registro de `labels.jsonl`, rode seu OCR/parser sobre
`imagem` e produza uma linha JSON com:

```json
{"id": "fb13-uber-1390", "valor_centavos": 1390, "viagem_km": 6.6,
 "categoria": null, "destino": "confirmado"}
```

Depois pontue:

```bash
python3 ferramentas/avaliar.py suas-extracoes.jsonl
```

Critério de acerto por foto:
- `valor_centavos` igual ao label (centavo exato, sem tolerância);
- nenhum valor de `nao_e_valor_centavos` pode ser o valor extraído
  (R$/km, taxa inclusa, espera, bônus % não são o valor do card);
- `viagem_km` igual ao label (tolerância 0,05 km);
- se não extraiu com certeza, `valor_centavos: null` +
  `destino: "conferir"` + `motivo` nomeado conta como falha segura
  (melhor que valor errado, pior que acerto — reporte separado).

Reporte sempre: acertos / falhas seguras / valores errados, por foto,
com o motivo. Valor errado é o defeito grave; falha segura é fila de
melhoria. Não declare o leitor provado com 3 fotos: prova é rua
(≥30 corridas, ≥3 dias, ≥95% completas, zero duplicadas, zero nomes).

## Armadilhas já rotuladas (não regredir)

- fb13 Uber R$13,90: R$1,91/km e R$1,02 de espera na mesma tela, 1,7x.
- fb15 Uber Comfort Exclusivo R$ 8.63: decimal com ponto, Est. R$2,78/km,
  +15% Uber Pro, diálogo sobreposto ao card.
- fb16 99 R$19,10: R$1,80/km, base dinâmica R$3,46 e parada R$0,70
  inclusas, 1 parada, 1,5x.

## Contexto do defeito atual (feedback 19, motor V3)

122 cards vistos, OCR disparado 119, OCR com valor 53, valor pousado 0.
O OCR reconhece dinheiro; o casamento com o registro é que não pousa.
Ao iterar, separe sempre: reconheceu? casou? pousou? Cada etapa com
destino nomeado e contador próprio.
