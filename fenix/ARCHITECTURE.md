# Fênix — arquitetura e contratos

## Stack
- Flutter/Dart; Android é o primeiro alvo.
- Kotlin para AccessibilityService, ciclo de vida, notificações e integração nativa.
- Riverpod para composição/estado; GoRouter para navegação.
- Firebase Auth para identidade; Cloud Firestore como fonte oficial e única persistência de negócio.
- Cache e fila offline nativos do SDK Firestore para operações pendentes. Não existe banco SQLite/Drift próprio, repositório local paralelo ou fallback que grave dados fora do Firebase.
- ML Kit Text Recognition local como fallback de OCR; imagens e texto bruto são transitórios.
- CI: formatação, análise estática, testes Dart, testes Android e builds por flavor quando o projeto Android for integrado.

## Camadas
1. `domain`: tipos imutáveis, regras financeiras e decisões puras.
2. `application`: casos de uso, validação, identidade e políticas de idempotência.
3. `data`: codecs e repositórios Firestore; nenhuma regra financeira.
4. `platform`: Kotlin, canais Flutter, acessibilidade, OCR e notificações.
5. `presentation`: telas, navegação, temas e feedback.

Dependências apontam para dentro. UI nunca calcula dinheiro; infraestrutura nunca decide regra de negócio.

## Firebase e dados
- Caminho raiz: `usuarios/{uid}`; cada sessão exige UID autenticado antes de ler ou gravar.
- Coleções: `corridas`, `lancamentos`, `fechamentos`, `config`.
- IDs de corrida e lançamento são criados no domínio antes da escrita e reutilizados em retries; não gerar um ID novo a cada tentativa.
- Toda gravação é escopada ao UID capturado no início da operação. Troca de conta invalida operações novas da sessão anterior.
- Firestore mobile mantém cache local e fila offline geridos pelo SDK. Esse cache não é uma base de negócio independente e não será acessado diretamente.
- A interface distingue estado pendente de sincronização de confirmação no servidor; não exibe falha de rede como sucesso remoto.
- Não há gravação local alternativa quando Firebase/Auth falha. Sem sessão válida, dados pessoais ficam indisponíveis e a UI apresenta recuperação/erro.
- Operações multi-documento que exigem atomicidade usam batch/transaction; transações são online-only e não serão usadas para prometer escrita offline.
- Regras de segurança são versionadas com o código e testadas no Emulator Suite antes de deploy.

## Invariantes financeiras
- `Money` usa centavos inteiros.
- Distâncias usam metros inteiros.
- Corrida provisória, agendada, cancelada, descartada, ambígua ou em conferência não entra no bruto confirmado.
- Particular/bônus é separado de ganhos de plataformas.
- Cancelamento sem taxa não cria ganho. No-show com taxa registra somente a taxa confirmada e zero km de destino.
- R$/km de app usa km das corridas de app, não km total do hodômetro quando há particular.
- Métricas de margem/custo/km exigem dia com km válido.
- Valores impossíveis ou sem evidência ficam pendentes; o sistema não inventa preço, km ou tempo.
- Arredondamento é explícito e ocorre somente na fronteira de apresentação.

## Leitor
Pipeline: evento bruto transitório -> classificação -> retrato imutável de oferta -> fila efêmera -> evidência forte de aceite -> casamento unívoco -> ciclo de corrida -> fechamento/valor final.
- Radar Uber (`Selecionar`) e lista 99 (`Escolher`) são apenas ofertas.
- Toast isolado/repetido ou desaparecimento de card não provam aceite.
- Nunca casar ofertas entre plataformas.
- Ambiguidade não é resolvida escolhendo arbitrariamente a mais recente.
- OCR tardio enriquece lacunas, não sobrescreve conflito.
- Corrida encadeada não funde registros.

### Leitura de cards — estado da implementação

- `PlatformRideOfferParser` interpreta valor, tempo, distância, categoria e localidade sem completar campos ausentes por inferência.
- Valores de tarifa por km/min não são tratados como preço total; velocidade em km/h não é distância de corrida.
- A tarifa automática respeita a faixa nativa de R$ 3,00 a R$ 600,00.
- `OfferReadEngine` acumula árvore de acessibilidade e OCR da mesma aparição, permite completar leituras parciais e bloqueia divergências.
- Capturas idênticas após aceite/encerramento/cancelamento recebem nova identidade; OCR atrasado permanece ligado à captura original.
- **Ainda não é integração concluída:** falta ligar o acumulador ao consumidor da fila durável, persistir o resultado antes do ACK e validar o parser com capturas reais sanitizadas de Uber e 99. Os testes atuais são fixtures sintéticas.
- Fechamento sem valor final ou km inválido vai para Conferir, fora do bruto.
- Uma notificação por corrida, sem bloquear interação com Uber/99.

## Privacidade
Texto bruto e imagem existem apenas no escopo transitório da captura. Persistir somente valor, km, tempo, categoria e bairro/cidade/UF. Nome, telefone, placa, endereço completo, nota/selos de passageiro e conteúdo livre não persistem.

## Migração
- Preservar applicationId e assinatura até plano explícito de identidade.
- Firebase é a fonte primária. Não criar SQLite/Drift nem importar dados para um banco local paralelo.
- Ler formatos legados por adaptadores; gravar no Firestore novo somente após backup verificado e reconciliação de UID.
- Migração é versionada, idempotente, retomável e com contagem/hash de origem/destino.
- Não misturar dados entre UIDs. Dados locais sem dono ficam isolados até decisão explícita de migração.
- Exclusão de conta percorre documentos, subcoleções, autenticação e caches gerenciáveis; falhas parciais são explícitas e retomáveis.

## Andaime Android legado — substituição obrigatória

**Estado atual: andaime de compatibilidade temporário; não é a arquitetura-alvo.**

A inspeção do diretório `fenix/android` encontrou 35 arquivos-fonte/teste Android, todos em Java e armazenados sob diretórios chamados `kotlin`; não há arquivos `.kt` nessa árvore. O serviço de acessibilidade legado é um monólito e não deve ser tratado como implementação modular Fênix.

Regras para esta fase:
- O código legado existe apenas para manter o contrato Android atual enquanto a nova implementação é construída.
- Nenhuma feature nova deve ser implementada nos arquivos Java copiados.
- Nenhum arquivo Java legado deve ser movido/renomeado para parecer Kotlin.
- Toda nova lógica Android Fênix deve ser escrita em Kotlin, em módulos pequenos com contratos explícitos e testes.
- O andaime só pode ser removido quando o módulo Kotlin substituto passar pelos testes de contrato e assumir o mesmo ponto de integração de produção.
- A migração é módulo a módulo; cada etapa deve listar arquivos legados substituídos, novo módulo Kotlin, testes de paridade e dependências restantes.

Ordem de substituição proposta:
1. Contratos de captura/eventos e canal Flutter-Dart.
2. Fila durável e política de retry/idempotência.
3. Extração de texto e normalização dos cards.
4. Classificação de plataforma/tipo de card e evidências de aceite.
5. Casamento de aparições com ciclos de corrida.
6. Notificações e projeção de estado.
7. Serviço de acessibilidade como adaptador fino, sem regras de negócio.

**Critério de conclusão:** o serviço de acessibilidade não contém parser, regra de aceite, casamento, persistência ou política financeira; apenas observa eventos nativos e delega aos módulos Kotlin. Até lá, o legado permanece explicitamente marcado como andaime e não como código novo.
