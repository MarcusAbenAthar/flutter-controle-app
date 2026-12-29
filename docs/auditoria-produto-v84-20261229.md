# Auditoria de produto/experiência — v84 (1.78.0+84), 29/12/2026

Somente leitura, a partir do código. Padrão Paulo: motorista novo entende sozinho em <1 min, sem manual.
Limitações: sem aparelho/rua, sem leitor de tela real, sem teste com motorista novo; layout julgado pelo código, não por captura.

## Imediato (2)
1. **Bolinha ligada sem permissão é beco** — `tela_conta.dart:2511-2525`: subtítulo manda "desligue e ligue de novo" pra abrir a permissão. Motorista novo não entende por que desligar pra ligar. Correção: botão direto "Liberar no Android" no mesmo lugar.
2. **Semáforo sem config salva ainda mostra campos de limiar editáveis** — `tela_conta.dart:2560-2600`: aviso diz que não mostra sinal, mas os campos verde/amarelo e "Salvar" seguem ativos com custo de exemplo no exemplo numérico. Risco: motorista salva limiar achando que vale. Correção: desabilitar campos até configurar o custo, ou botão "Configurar meu custo" levando à tela inicial.

## Próximo ciclo (4)
3. **Onboarding longo** — `tela_onboarding.dart:36-40,270-330`: 5 campos + meta + dois blocos de explicação antes do "Começar". Exemplos rotulados ajudam, mas <1 min é apertado pra quem nunca calculou. Correção: meta fora da primeira tela ou recolhida em "opcional".
4. **Conta gigante** — `tela_conta.dart` (2.658 linhas): seções fechadas por padrão seguram, mas Leitura mistura monitoramento, feedback, OCR, bateria, diagnóstico e depurador numa seção só. Correção: diagnóstico/depurador em subseção própria fechada.
5. **Texto do OCR longo demais** — `tela_conta.dart:2071-2095`: subtítulo com 8 linhas sobre captura/retenção. Correto e honesto, mas motorista novo pula. Correção: 2 linhas + "saiba mais" expansível, sem esconder a retenção de 30 min.
6. **Acessibilidade do app fina** — Semantics só em 2 pontos da Conta, zero nas outras telas (grep). IconButtons têm tooltip (bom), mas status de corrida usa símbolo+texto (✓/⚠/●) sem rótulo falado dedicado. Correção: Semantics nos status e nos cartões de valor.

## Fila (3)
7. Limiares do semáforo visíveis mesmo com semáforo desligado (`tela_conta.dart:2546+`): recolher até ligar.
8. Resumo da seção usa ●/○ sem texto falado (`tela_conta.dart:2497-2503`): leitor de tela lê símbolo solto.
9. 15 usos de fonte 10–12px nas telas/widgets: conferir no aparelho com fonte do sistema ampliada.

## O que está bom (evidência)
- Onboarding: exemplo rotulado, "Configurar uma vez" × "Lançar todo dia", período em cada rótulo, pular sem travar.
- Semáforo: aviso de banimento antes de ligar, "Não ligar" como saída fácil, onde o sinal aparece e só oferta exclusiva explicados, custo de exemplo nunca chamado de "seu custo".
- Bolinha/semáforo desligados por padrão, permissão só ao ligar.
- Popup de acessibilidade: um toque, "Agora não" sem prender, passos numerados.
- Corridas: seção "conferir" separada, status em linguagem de motorista, filtro com rótulo do que está mostrando.
- Conta em seções fechadas, barra inferior com 5 destinos rotulados.
