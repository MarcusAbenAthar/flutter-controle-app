# Comparador Golden com tolerância controlada

O comparador tolerante fica isolado em
`test/helpers/golden_tolerance_comparator.dart`. Ele não altera
`goldenFileComparator`, não substitui `matchesGoldenFile` e não modifica
os PNGs de referência. Os testes existentes continuam estritos até que um
teste opte explicitamente por chamar a função tolerante.

## Limites padrão

- **Intensidade:** diferença máxima de 8 níveis em cada canal RGB.
- **Extensão:** no máximo 1% dos pixels desprotegidos pode exceder o limite
  de intensidade.
- **Alpha:** igualdade exata.
- **Dimensões:** igualdade obrigatória.
- **Regiões críticas:** igualdade RGBA exata, independente dos limites globais.

Os dois limites globais medem coisas diferentes. O primeiro limita a
magnitude da diferença em um pixel; o segundo limita quantos pixels podem
ultrapassá-la. A proporção é calculada sobre pixels não protegidos.

## Valores financeiros e outros dados críticos

A função recebe `GoldenProtectedRegion` com retângulos em coordenadas da
imagem. Qualquer diferença RGBA dentro dessas regiões reprova imediatamente.
O chamador deve mapear os retângulos a partir do layout real do preview.
Não se deve habilitar tolerância numa tela financeira sem mapear e testar
as regiões que contêm valores, saldos, totais e indicadores relevantes.

## Calibração sintética

`test/helpers/golden_tolerance_comparator_test.dart` valida:
1. variação RGB de baixa intensidade aceita;
2. 2% de pixels divergentes reprovados pelo limite de 1%;
3. alteração de um único pixel em região protegida reprovada;
4. dimensões diferentes reprovadas.

Nenhum Golden de produto é atualizado por esses testes.
