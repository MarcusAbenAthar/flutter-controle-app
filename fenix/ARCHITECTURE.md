# Fênix — arquitetura e contratos

## Stack alvo

- Flutter/Dart para UI multiplataforma futura; Android é o primeiro alvo.
- Kotlin para integrações Android inevitavelmente nativas (AccessibilityService, captura de tela/OCR, notificações e ciclo de vida).
- Riverpod para composição/estado de UI; GoRouter para navegação.
- SQLite/Drift para persistência local transacional e migrações versionadas.
- Firebase Auth/Firestore apenas como sincronização opcional; não como dependência de disponibilidade.
- ML Kit Text Recognition local como fallback de OCR, nunca como caminho primário.
- CI: format, analyze, testes Dart, testes Android, build debug e gates de release/flavor.

As versões de dependências serão fixadas após verificação de compatibilidade do SDK e CI. Não usar `any`, não atualizar major sem teste de migração.

## Camadas

1. `domain`: tipos imutáveis, regras financeiras, estados e decisões puras. Sem Flutter, Firebase, banco ou relógio global.
2. `application`: casos de uso, orquestração, relógio injetável, filas e políticas de retry.
3. `data`: Drift, adaptadores legados, outbox, Firebase e codecs versionados.
4. `platform`: Kotlin, MethodChannel/EventChannel, AccessibilityService, OCR, notificações e permissões.
5. `presentation`: telas, navegação, acessibilidade visual, temas e feedback.

Dependências apontam para dentro. UI nunca calcula dinheiro; infraestrutura nunca decide regra de negócio.

## Invariantes financeiras

- `Money` usa centavos inteiros.
- Distâncias usam metros inteiros.
- Corrida provisória, agendada, cancelada, descartada, ambígua ou em conferência não entra no bruto confirmado.
- Particular/bônus é separado de ganhos de plataformas.
- Cancelamento sem taxa não cria ganho. No-show com taxa registra somente a taxa confirmada e zero km de destino.
- R$/km de app usa km das corridas de app, não km total do odômetro quando há particular.
- Métricas de margem/custo/km exigem dia com km válido. Dia sem km continua no histórico, mas não é usado para produzir métricas falsas.
- Valores impossíveis ou sem evidência ficam pendentes; o sistema não inventa preço, km ou tempo.
- Arredondamento é explícito e ocorre somente na fronteira de apresentação/persistência monetária.

## Leitor

Pipeline: evento bruto transitório -> classificação -> retrato imutável de oferta -> fila efêmera -> evidência forte de aceite -> casamento unívoco -> ciclo de corrida -> fechamento/valor final.

- Radar Uber (`Selecionar`) e lista 99 (`Escolher`) são apenas ofertas.
- Oferta exclusiva 99 pode não expor botão Aceitar; classificação usa sinais combinados, não cor isolada.
- Toast isolado/repetido não cria nem cancela corrida.
- Nunca casar ofertas entre plataformas.
- Ambiguidade não é resolvida escolhendo arbitrariamente o mais recente.
- Retrato mantém identidade e proveniência; OCR tardio enriquece lacunas, não sobrescreve conflito.
- Corrida encadeada não funde registros.
- Fechamento sem valor final ou com km inválido vai para Conferir, fora do bruto.
- Uma notificação por corrida, sem bloquear interação com Uber/99.
- Eventos atrasados/repetidos e reinício do processo não podem gerar duplicidade.

## Privacidade

Texto bruto e imagem existem apenas no escopo transitório da captura. Extração mantém somente valor, km, tempo, categoria, bairro/cidade/UF e sinais técnicos mínimos. Nome, telefone, placa, endereço completo, nota/selos de passageiro e conteúdo livre não persistem. Hashes não substituem a regra de minimização: não persistir identificadores derivados de PII.

## Migração

- Preservar package name e assinatura até plano explícito de identidade; não trocar applicationId nesta etapa.
- Ler formatos legados em adaptadores isolados; gravar apenas schema novo após backup verificado.
- Migração é versionada, idempotente, retomável e com contagem/hash de origem/destino.
- Não misturar dados entre UIDs. Dados locais sem dono ficam isolados até decisão explícita.
- Exclusão de conta percorre local, outbox, nuvem, cache e backups gerenciáveis; falha parcial é visível e retomável.
