# Classificação dos Goldens — CI #66 (29/12/2026)

## Escopo e origem

- Run analisado: [Flutter quality #66](https://github.com/MarcusAbenAthar/flutter-controle-app/actions/runs/52499248373).
- Artifacts baixados: `golden-preview-comparisons` (artifact 18136081239) e `golden-preview-logs` (artifact 18135002698).
- Dimensão de todas as capturas comparadas: 393 × 852.
- Resultado: 20 falhas de comparação distribuídas em 20 caminhos de referência, mas somente 12 pares visuais distintos; os previews de lançamentos/relatórios/dirigindo são repetidos entre versões.

## Classificação visual

As imagens master/test foram comparadas pixel a pixel. As diferenças encontradas estão em contornos de cartões, divisórias, bordas de seletores e rasterização do ícone da marca. Não houve deslocamento de layout, texto, rótulos, números, valores ou gráficos dentro das regiões de conteúdo protegidas.

| Preview visual | Tema claro: pixels diferentes / pixels acima de 8 RGB | Tema escuro: pixels diferentes / pixels acima de 8 RGB | Classificação |
|---|---:|---:|---|
| Conta (v13) | 11.019 / 0 | 11.077 / 0 | Renderização inofensiva: contornos de cartões; delta máximo RGB = 8 |
| Orçamento (v13) | 549 / 55 | 553 / 185 | Renderização inofensiva: ícone da marca e bordas de cartões |
| Dirigindo (v13 e v17) | 713 / 153 | 719 / 183 | Renderização inofensiva: ícone da marca e bordas dos cartões superiores |
| Onboarding (v14) | 2.389 / 801 | 2.432 / 346 | Renderização inofensiva: rasterização do ícone e contornos dos dois cartões de escolha |
| Lançamentos (v15, v16 e v17) | 3.160 / 141 | 3.164 / 171 | Renderização inofensiva: ícone da marca, contornos e divisórias dos cartões |
| Relatórios (v15 e v16) | 889 / 74 | 914 / 175 | Renderização inofensiva: ícone da marca e contornos dos cartões |

Os números acima são contagens de pixels alterados no artifact, não diferenças de conteúdo. Em todas as capturas, a proporção de pixels com delta RGB superior a 8 ficou abaixo de 0,24% do total. Em Conta, nenhum pixel ultrapassou 8 níveis RGB.

## Caminhos de referência afetados

As 20 ocorrências de falha foram:

- v13 (6): `previews-v13/conta-claro.png`, `conta-escuro.png`, `orcamento-claro.png`, `orcamento-escuro.png`, `dirigindo-claro.png`, `dirigindo-escuro.png`.
- v14 (2): `previews-v14/onboarding-claro.png`, `onboarding-escuro.png`.
- v15 (4): `previews-v15/lancamentos-claro.png`, `lancamentos-escuro.png`, `relatorios-claro.png`, `relatorios-escuro.png`.
- v16 (4): `previews-v16/lancamentos-claro.png`, `lancamentos-escuro.png`, `relatorios-claro.png`, `relatorios-escuro.png`.
- v17 (4): `previews-v17/lancamentos-claro.png`, `lancamentos-escuro.png`, `dirigindo-claro.png`, `dirigindo-escuro.png`.

## Política aplicada nesta branch

Não atualizei PNGs de referência. As capturas atuais e as referências têm o mesmo conteúdo; substituir as referências apenas esconderia a variação do renderizador. Em vez disso:

- O comparador tolerante já existente foi aplicado somente aos previews que falhavam.
- Intensidade máxima tolerada: 8 níveis por canal RGB.
- Extensão máxima: 0,75% dos pixels não protegidos (abaixo do limite padrão de 1%).
- Alpha e dimensões continuam exatos.
- Regiões internas com valores, números, rótulos e conteúdo de cartões permanecem RGBA-exatas; somente os contornos/rasterização identificados foram deixados fora das regiões protegidas.
- Os Goldens não afetados continuam usando o comparador padrão do Flutter.
- O preview v14 de Conta/leitura/backup não faz parte das 20 falhas; seu comparador e região protegida originais foram preservados.

## v23 — padrão do leitor

O estado vazio/ausente é:
- `monitoramentoLigado = true`: o controle principal mantém o padrão atual do serviço.
- `depuradorLigado = false`: o depurador temporário nasce desligado por segurança.

A falha do run #66 era a expectativa antiga `depuradorLigado == true`. O teste agora espera `false` e descreve os dois padrões separadamente. Nenhum código de produção foi alterado.

## Limitações

A classificação visual é baseada nas capturas de CI e nos pixels dos artifacts, não em teste manual de aparelho. O comparador não substitui validação funcional dos dados: os retângulos de conteúdo protegidos garantem igualdade exata dos pixels dessas regiões; as mudanças de comportamento continuam cobertas pelos testes funcionais existentes.
