# Auditoria dos Golden previews — v84

**Branch:** `fix/ci-goldens-v23-estabilidade-v84`  
**Base:** `123e7f4c4b00854bf2b5522a499a5320245526ef`  
**Artifact inspecionado:** `golden-comparisons`, run #57, artifact 18134227680 (705,541 bytes).  
**Run #66:** falhou; ver relatório da auditoria. Nenhuma referência foi alterada na main.

## Método

O ZIP contém, para cada tela/tema, imagem de referência (`masterImage`), imagem renderizada (`testImage`), diferença isolada e diferença mascarada. As 20 falhas reportadas pelo CI são repetições dos mesmos seis pares visuais em diferentes versões de preview (v13–v17). Comparei as imagens lado a lado e inspecionei as regiões de diferença. Não usei somente o percentual de pixels como critério.

## Classificação por par visual

| Tela | Tema | Diferença | Pixels | Classificação | Justificativa |
|---|---:|---:|---:|---|---|
| Conta | claro | 3,29% | 11.019 | Renderização inofensiva | Contornos finos de cartões/seções; texto, ícones, ordem e geometria permanecem iguais. |
| Conta | escuro | 3,31% | 11.077 | Renderização inofensiva | Mesmo padrão do tema claro: bordas/antialiasing dos cartões, sem mudança de conteúdo. |
| Dirigindo | claro | 0,21% | 713 | Renderização inofensiva | Pequenas diferenças de contorno em cartões e controles; elementos e conteúdo coincidem. |
| Dirigindo | escuro | 0,21% | 719 | Renderização inofensiva | Mesmo padrão do tema claro. |
| Lançamentos | claro | 0,94% | 3.160 | Renderização inofensiva | Contornos e divisores de cartões/listas; valores e hierarquia visual permanecem iguais. |
| Lançamentos | escuro | 0,94% | 3.164 | Renderização inofensiva | Mesmo padrão do tema claro. |
| Onboarding | claro | 0,71% | 2.389 | Renderização inofensiva | Bordas de cartões e antialiasing; os blocos, textos e controles mantêm posição e dimensão. |
| Onboarding | escuro | 0,73% | 2.432 | Renderização inofensiva | Mesmo padrão do tema claro. |
| Orçamento | claro | 0,16% | 549 | Renderização inofensiva | Diferenças pontuais de contorno; nenhum texto ou componente deslocado. |
| Orçamento | escuro | 0,17% | 553 | Renderização inofensiva | Mesmo padrão do tema claro. |
| Relatórios | claro | 0,27% | 889 | Renderização inofensiva | Bordas/divisores e antialiasing; conteúdo e gráficos preservados. |
| Relatórios | escuro | 0,27% | 914 | Renderização inofensiva | Mesmo padrão do tema claro. |

## Cobertura das 20 falhas

| Preview | Falhas | Pares visuais |
|---|---:|---|
| v13 | 6 | Conta claro/escuro, Dirigindo claro/escuro, Orçamento claro/escuro |
| v14 | 2 | Onboarding claro/escuro |
| v15 | 4 | Lançamentos claro/escuro, Relatórios claro/escuro |
| v16 | 4 | Lançamentos claro/escuro, Relatórios claro/escuro |
| v17 | 4 | Lançamentos claro/escuro, Dirigindo claro/escuro |
| **Total** | **20** | **12 imagens renderizadas distintas** |

## Decisão

As 20 comparações falham por diferenças de renderização de bordas/contornos e antialiasing, não por alterações de texto, valor, navegação, tamanho/posição dos componentes ou conteúdo. São atualizações de referência permitidas por esta auditoria. Nenhuma diferença foi atribuída aos seis bloqueadores do Piloto; não há evidência visual de que esses bloqueadores tenham alterado estas seis telas de preview.

A branch contém uma etapa restrita que executa `--update-goldens` apenas nos testes v13–v17 e grava os novos PNGs na própria branch de auditoria. O job só roda para esta branch, não altera PRs #8–#15 e não faz merge/publicação.

## v23 — padrão do leitor

`EstadoLeitor.monitoramentoLigado` e `estadoLeitorDeMapa(...)` mantêm `true` como padrão para campo ausente/mapa legado. `depuradorLigado` mantém `false`, por privacidade. O teste anterior exigia `depuradorLigado == true`; foi corrigido para `false`, sem mudar comportamento de produção.

## Comparação adicional no artifact do run #66 (não é falha Golden)

O artifact do run #66 também contém `conta-leitura-backup-claro` e `conta-leitura-backup-escuro`. A comparação acusa, respectivamente, 73,75% (246.929 pixels) e 71,99% (241.053 pixels) de diferença. A inspeção mostra mudança estrutural real: o baseline antigo praticamente não contém os cartões/seções que aparecem na renderização atual. Não é antialiasing. Esses dois arquivos **não** fazem parte das 20 falhas reportadas, e foram deliberadamente excluídos da atualização automática. A etapa de commit usa uma lista explícita dos 20 caminhos falhos; não adiciona o diretório inteiro.
