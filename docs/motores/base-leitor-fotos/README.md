# Base de fotos reais do leitor (privada, local)

Criada em 2027-01-01 a pedido do Marcus: base para treinar/testar o leitor
com fotos reais dos feedbacks.

## Regras

- **Nunca** vai para o repo público nem para bucket público.
- Nome de passageiro, rua e número sempre mascarados — não ajudam a treinar
  valor/km/categoria e expõem o passageiro. Bairro, cidade e UF ficam
  (na foto quando dá, sempre nos labels).
- Resto da foto é real: valor, dinâmico, R$/km, taxas inclusas, km/min,
  paradas, categoria, mapa.
- EXIF removido na sanitização. Originais continuam onde estavam
  (`hidden_files/feedback*/`), esta base guarda só a versão sanitizada.
- Sem IA no leitor: a base serve como **regressão determinística**
  (OCR/parser tem que extrair o label e rejeitar os `nao_e_valor`),
  não como treino de modelo.

## Estrutura

- `labels.jsonl` — um registro por foto: app, categoria, valor em centavos,
  embarque/viagem km+min, paradas, dinâmico, valores que NÃO são o valor
  (R$/km, taxa inclusa, espera), bairro/cidade/UF, sha256, split.
- `imagens-sanitizadas/` — JPGs mascarados.
- `INVENTARIO.md` — o que existe, o que falta, próximos feedbacks.
- `ferramentas/validar.py` — confere labels × arquivos × hashes.
- `PARA-O-GPT.md` — instruções de uso/iteração para o GPT (ler primeiro).
- `schema-labels.json` — schema de cada registro de `labels.jsonl`.
- `manifest.json` — resumo/contagem da base.
- `ferramentas/avaliar.py` — pontua extrações do OCR/parser × labels.
- `supabase-schema-preparado.sql` + `supabase-inserts.sql` — schema privado
  e inserts preparados, **não aplicados** (exige ordem do Marcus).
- `export/base-leitor-fotos-gpt.zip` — pacote exportável sanitizado.

## Como adicionar foto nova

1. Abrir o pacote do feedback e ver a foto (regra da prova visual).
2. Mascarar nome/rua/número; manter bairro/cidade/UF e o resto real.
3. Rotular em `labels.jsonl` com valor esperado e os não-valores.
4. Rodar `python3 ferramentas/validar.py`.
5. Split: tudo `regressao` até haver volume; depois separar
   treino/validação sem vazar a mesma corrida nos dois.
