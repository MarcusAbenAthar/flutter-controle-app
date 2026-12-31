import 'package:flutter_test/flutter_test.dart';

import 'package:controle/models/lancamento.dart';

import 'package:controle/services/leitura_corrida.dart';
import 'package:controle/services/repository.dart';

void main() {
  group('consistência atômica corrida e lançamento diário', () {
    Corrida corrida({
      required String id,
      required double valor,
      String origem = 'Uber',
    }) => Corrida(
      data: '2026-12-27',
      hora: '12:00',
      valor: valor,
      origem: origem,
      id: id,
      automatica: true,
      status: 'fechada',
    );

    test('substituição aplica apenas a diferença de valor e km automático', () {
      final atual = calcularLancamentoAposCorridaAutomatica(
        atual: const Lancamento(
          data: '2026-12-27',
          bruto: 20,
          km: 10,
          combustivel: 5,
        ),
        anterior: corrida(id: 'a', valor: 20),
        nova: corrida(id: 'a', valor: 15),
        kmAutomaticoAntes: 10,
        kmAutomaticoDepois: 8.2,
      );

      expect(atual.bruto, 15);
      expect(atual.km, 8.2);
      expect(atual.combustivel, 5);
    });

    test('não sobrescreve quilometragem manual maior que a automática', () {
      final atual = calcularLancamentoAposCorridaAutomatica(
        atual: const Lancamento(
          data: '2026-12-27',
          bruto: 20,
          km: 35,
        ),
        anterior: corrida(id: 'a', valor: 20),
        nova: corrida(id: 'a', valor: 25),
        kmAutomaticoAntes: 10,
        kmAutomaticoDepois: 12,
      );

      expect(atual.bruto, 25);
      expect(atual.km, 35);
    });

    test('mudança entre particular e app move valor entre bônus e bruto', () {
      final atual = calcularLancamentoAposCorridaAutomatica(
        atual: const Lancamento(
          data: '2026-12-27',
          bruto: 30,
          bonus: 12,
        ),
        anterior: corrida(id: 'a', valor: 12, origem: 'Particular'),
        nova: corrida(id: 'a', valor: 18, origem: 'Uber'),
        kmAutomaticoAntes: 0,
        kmAutomaticoDepois: 0,
      );

      expect(atual.bruto, 48);
      expect(atual.bonus, 0);
    });

    test('reprocessar a mesma corrida não duplica valores', () {
      final mesma = corrida(id: 'a', valor: 20);
      final atual = calcularLancamentoAposCorridaAutomatica(
        atual: const Lancamento(
          data: '2026-12-27',
          bruto: 20,
          km: 8,
        ),
        anterior: mesma,
        nova: mesma,
        kmAutomaticoAntes: 8,
        kmAutomaticoDepois: 8,
      );

      expect(atual.bruto, 20);
      expect(atual.km, 8);
    });
  });

  group('marcador estrutural do card Uber', () {
    const marcador = 'Card Uber sem texto exposto';

    test('farejador Dart classifica o marcador como oferta provável', () {
      final detector = DetectorOferta();

      expect(detector.farejar([marcador]), Farejo.ofertaProvavel);
      expect(detector.acordaLeituraPesada([marcador]), isTrue);
    });

    test('parser preserva a oferta como pendente sem inventar valor', () {
      final leitura = interpretarTela(
        'com.ubercab.driver',
        [marcador],
      );

      expect(leitura, isNotNull);
      expect(leitura!.fase, FaseCorrida.oferta);
      expect(leitura.cardSemTexto, isTrue);
      expect(leitura.valor, 0);
      expect(leitura.tipoOferta, 'estrutural');
    });

    test('pipeline cria retrato pendente sem transformar em corrida', () {
      final resultado = processarEventosLeituraDetalhado(
        existentes: const [],
        eventos: [
          EventoLeitura(
            quando: DateTime(2026, 12, 27, 12),
            pacote: 'com.ubercab.driver',
            textos: [marcador],
          ),
        ],
      );

      expect(resultado.cardsPendentes, hasLength(1));
      final card = resultado.cardsPendentes.values.single;
      expect(card.app, 'Uber');
      expect(card.valor, 0);
      expect(card.tipoOferta, 'estrutural');
      expect(resultado.tocadas, isEmpty);
    });

    test('OCR sem texto reconhecido ainda gera oferta pendente', () {
      final leitura = interpretarTela(
        'com.ubercab.driver',
        ['Valor lido da tela'],
      );

      expect(leitura, isNotNull);
      expect(leitura!.fase, FaseCorrida.oferta);
      expect(leitura.lidoDaTela, isTrue);
      expect(leitura.valor, 0);
    });

    test('pipeline preserva OCR vazio como retrato pendente', () {
      final resultado = processarEventosLeituraDetalhado(
        existentes: const [],
        eventos: [
          EventoLeitura(
            quando: DateTime(2026, 12, 27, 12, 1),
            pacote: 'com.ubercab.driver',
            textos: const ['Valor lido da tela'],
          ),
        ],
      );

      expect(resultado.cardsPendentes, hasLength(1));
      expect(resultado.cardsPendentes.values.single.valor, 0);
      expect(resultado.cardsPendentes.values.single.lidoDaTela, isTrue);
      expect(resultado.tocadas, isEmpty);
    });

    test('expiração identifica candidato estrutural que não teve aceite', () {
      final inicio = DateTime(2026, 12, 27, 12);
      final resultado = processarEventosLeituraDetalhado(
        existentes: const [],
        eventos: [
          EventoLeitura(
            quando: inicio,
            pacote: 'com.ubercab.driver',
            textos: const [marcador],
          ),
          EventoLeitura(
            quando: inicio.add(const Duration(minutes: 31)),
            pacote: 'com.ubercab.driver',
            textos: const ['Comfort', '10 min'],
          ),
        ],
      );

      expect(
        resultado.falhas.any(
          (f) => f.sigla == SiglaFalha.cls &&
              f.motivo == 'card-estrutural-expirado-sem-aceite',
        ),
        isTrue,
      );
    });
  });

  group('deduplicação da captura OCR', () {
    test('pula somente o mesmo card contínuo que já rendeu valor', () {
      expect(
        DetectorOferta.devePularMesmaAparicao(
          assinaturaIgual: true,
          gapMs: 3500,
          ultimaCapturaRendeuValor: true,
          houveFaseForteEntreCapturas: false,
        ),
        isTrue,
      );
    });

    test('não pula se a captura anterior não encontrou valor', () {
      expect(
        DetectorOferta.devePularMesmaAparicao(
          assinaturaIgual: true,
          gapMs: 3500,
          ultimaCapturaRendeuValor: false,
          houveFaseForteEntreCapturas: false,
        ),
        isFalse,
      );
    });

    test('não pula após uma fase forte', () {
      expect(
        DetectorOferta.devePularMesmaAparicao(
          assinaturaIgual: true,
          gapMs: 3500,
          ultimaCapturaRendeuValor: true,
          houveFaseForteEntreCapturas: true,
        ),
        isFalse,
      );
    });

    test('não pula quando a assinatura mudou ou o intervalo expirou', () {
      expect(
        DetectorOferta.devePularMesmaAparicao(
          assinaturaIgual: false,
          gapMs: 3500,
          ultimaCapturaRendeuValor: true,
          houveFaseForteEntreCapturas: false,
        ),
        isFalse,
      );
      expect(
        DetectorOferta.devePularMesmaAparicao(
          assinaturaIgual: true,
          gapMs: 10000,
          ultimaCapturaRendeuValor: true,
          houveFaseForteEntreCapturas: false,
        ),
        isFalse,
      );
    });
  });

  group('placar CLS/ENT da auditoria estrutural', () {
    test('conta candidato estrutural expirado no CLS da versão capturada', () {
      final linha = FalhaEtiquetada(
        quando: DateTime(2026, 12, 27, 12),
        sigla: SiglaFalha.cls,
        pkg: 'uber',
        ocr: false,
        motivo: 'card-estrutural-expirado-sem-aceite',
        assinatura: 'uber|estrutural|1200',
      ).linha(72);

      final placar = placarFalhas(linha, 72);
      expect(placar[SiglaFalha.cls], 1);
      expect(placar[SiglaFalha.ent], 0);
      expect(
        textoPlacarFalhas(linha, 72),
        contains('CLS=1 ENT=0'),
      );
    });
  });

  group('taxonomia de falhas do ciclo', () {
    test('novos motivos não caem no rótulo genérico', () {
      expect(
        motivoFechado(SiglaFalha.cas, 'evento-de-ciclo-obsoleto'),
        'evento-de-ciclo-obsoleto',
      );
      expect(
        motivoFechado(SiglaFalha.cas, 'aceite-repetido-de-corrida-encerrada'),
        'aceite-repetido-de-corrida-encerrada',
      );
      expect(
        motivoFechado(SiglaFalha.cas, 'andamento-atrasado-sem-alvo'),
        'andamento-atrasado-sem-alvo',
      );
      expect(
        motivoFechado(SiglaFalha.fch, 'tela-final-anterior-ao-fechamento'),
        'tela-final-anterior-ao-fechamento',
      );
    });
  });

  group('integração do pipeline de aceite', () {
    const baseMs = 1798372800000;
    EventoLeitura aceiteEm(int offsetMs) => EventoLeitura(
      quando: DateTime.fromMillisecondsSinceEpoch(baseMs + offsetMs),
      pacote: 'com.ubercab.driver',
      textos: const ['Corrida aceita'],
    );

    Corrida corridaAtiva() => Corrida(
      data: '2026-12-27',
      hora: '12:00',
      valor: 0,
      origem: 'Uber',
      categoria: 'UberX',
      id: 'ativa-original',
      automatica: true,
      status: 'rascunho',
      inicioMs: baseMs,
      atualizadaMs: baseMs,
    );

    Corrida corridaFechada() => Corrida(
      data: '2026-12-27',
      hora: '12:00',
      valor: 20,
      origem: 'Uber',
      categoria: 'UberX',
      id: 'fechada-original',
      automatica: true,
      status: 'fechada',
      inicioMs: baseMs,
      fimMs: baseMs + const Duration(minutes: 8).inMilliseconds,
      atualizadaMs: baseMs + const Duration(minutes: 8).inMilliseconds,
    );

    test('aceite repetido não cria segunda corrida ativa sem sinal de progresso', () {
      final resultado = processarEventosLeituraDetalhado(
        existentes: [corridaAtiva()],
        eventos: [aceiteEm(const Duration(minutes: 6).inMilliseconds)],
      );

      expect(resultado.tocadas, hasLength(1));
      expect(resultado.tocadas.single.id, 'ativa-original');
      expect(resultado.tocadas.single.inicioMs, baseMs);
    });

    test('aceite repetido dentro da vida da corrida fechada não cria registro', () {
      final resultado = processarEventosLeituraDetalhado(
        existentes: [corridaFechada()],
        eventos: [aceiteEm(const Duration(minutes: 1).inMilliseconds)],
      );

      expect(resultado.tocadas, isEmpty);
      expect(
        resultado.falhas.any(
          (f) => f.motivo == 'aceite-repetido-de-corrida-encerrada',
        ),
        isTrue,
      );
    });

    test('aceite novo após progresso real separa corridas encadeadas', () {
      final progresso = EventoLeitura(
        quando: DateTime.fromMillisecondsSinceEpoch(
          baseMs + const Duration(minutes: 3).inMilliseconds,
        ),
        pacote: 'com.ubercab.driver',
        textos: const ['A caminho do destino'],
      );
      final resultado = processarEventosLeituraDetalhado(
        existentes: [corridaAtiva()],
        eventos: [
          aceiteEm(0),
          progresso,
          aceiteEm(const Duration(minutes: 6).inMilliseconds),
        ],
      );

      expect(resultado.tocadas, hasLength(2));
      final anterior = resultado.tocadas.singleWhere(
        (c) => c.id == 'ativa-original',
      );
      final nova = resultado.tocadas.singleWhere(
        (c) => c.id != 'ativa-original',
      );
      expect(anterior.status, isNot('rascunho'));
      expect(anterior.fimMs, baseMs +
          const Duration(minutes: 3).inMilliseconds);
      expect(nova.inicioMs, baseMs +
          const Duration(minutes: 6).inMilliseconds);
    });

    test('aceite depois do fechamento cria uma corrida nova', () {
      final resultado = processarEventosLeituraDetalhado(
        existentes: [corridaFechada()],
        eventos: [aceiteEm(const Duration(minutes: 10).inMilliseconds)],
      );

      expect(resultado.tocadas, hasLength(1));
      expect(resultado.tocadas.single.id, isNot('fechada-original'));
      expect(
        resultado.tocadas.single.inicioMs,
        baseMs + const Duration(minutes: 10).inMilliseconds,
      );
    });
  });

  group('eventos atrasados entre lotes', () {
    final corridaMaisNova = Corrida(
      data: '2026-12-27',
      hora: '12:10',
      valor: 0,
      origem: 'Uber',
      categoria: 'UberX',
      id: 'corrida-mais-nova',
      automatica: true,
      status: 'rascunho',
      inicioMs: 1798373400000,
      atualizadaMs: 1798373520000,
    );

    test('andamento antigo sem alvo não cria corrida duplicada', () {
      final evento = EventoLeitura(
        quando: DateTime.fromMillisecondsSinceEpoch(
          1798373340000,
        ),
        pacote: 'com.ubercab.driver',
        textos: const ['A caminho do destino'],
      );

      final leitura = interpretarTela(evento.pacote, evento.textos);
      expect(leitura?.fase, FaseCorrida.andamento);

      final resultado = processarEventosLeituraDetalhado(
        existentes: [corridaMaisNova],
        eventos: [evento],
      );

      expect(resultado.tocadas, isEmpty);
      expect(
        resultado.falhas.any(
          (f) => f.motivo == 'andamento-atrasado-sem-alvo',
        ),
        isTrue,
      );
    });

    test('embarque antigo sem alvo não cria rascunho duplicado', () {
      final evento = EventoLeitura(
        quando: DateTime.fromMillisecondsSinceEpoch(
          corridaMaisNova.inicioMs - 60000,
        ),
        pacote: 'com.ubercab.driver',
        textos: const ['Cheguei'],
      );

      final leitura = interpretarTela(evento.pacote, evento.textos);
      expect(leitura?.fase, FaseCorrida.aceita);
      expect(leitura?.embarque, isTrue);

      final resultado = processarEventosLeituraDetalhado(
        existentes: [corridaMaisNova],
        eventos: [evento],
      );

      expect(resultado.tocadas, isEmpty);
      expect(
        resultado.falhas.any(
          (f) => f.motivo == 'embarque-atrasado-sem-alvo',
        ),
        isTrue,
      );
    });

    test('helper não trata evento contemporâneo como atrasado', () {
      expect(
        andamentoAtrasadoSemAlvo(
          corridas: [corridaMaisNova],
          app: 'Uber',
          eventoMs: corridaMaisNova.inicioMs,
        ),
        isFalse,
      );
    });

    test('helper ignora outro app e corrida agendada', () {
      Corrida agendadaComStatus(String status) => Corrida(
        data: '2026-12-27',
        hora: '12:10',
        valor: 0,
        origem: 'Uber',
        id: status,
        automatica: true,
        status: status,
        inicioMs: corridaMaisNova.inicioMs,
        atualizadaMs: corridaMaisNova.atualizadaMs,
      );
      expect(
        andamentoAtrasadoSemAlvo(
          corridas: [corridaMaisNova],
          app: '99',
          eventoMs: corridaMaisNova.inicioMs - 1,
        ),
        isFalse,
      );
      for (final agendada in [
        agendadaComStatus('agendada'),
        agendadaComStatus('agendada-vencida'),
      ]) {
        expect(
          andamentoAtrasadoSemAlvo(
            corridas: [agendada],
            app: 'Uber',
            eventoMs: corridaMaisNova.inicioMs - 1,
          ),
          isFalse,
        );
      }
    });
  });

  group('idempotência de aceite após fechamento', () {
    final corridaFechada = Corrida(
      data: '2026-12-27',
      hora: '12:00',
      valor: 20,
      origem: 'Uber',
      categoria: 'UberX',
      id: 'corrida-fechada',
      automatica: true,
      status: 'fechada',
      inicioMs: 1798372800000,
      fimMs: 1798374000000,
      atualizadaMs: 1798374000000,
    );

    test('aceite repetido dentro da vida registrada já está representado', () {
      expect(
        aceiteJaRepresentadoPorCorridaEncerrada(
          corridas: [corridaFechada],
          app: 'Uber',
          categoria: 'UberX',
          eventoMs: 1798372860000,
        ),
        isTrue,
      );
    });

    test('novo aceite posterior ao fim não é suprimido', () {
      expect(
        aceiteJaRepresentadoPorCorridaEncerrada(
          corridas: [corridaFechada],
          app: 'Uber',
          categoria: 'UberX',
          eventoMs: 1798374060000,
        ),
        isFalse,
      );
    });

    test('não cruza aplicativo nem categoria explícita', () {
      expect(
        aceiteJaRepresentadoPorCorridaEncerrada(
          corridas: [corridaFechada],
          app: '99',
          categoria: 'UberX',
          eventoMs: 1798372860000,
        ),
        isFalse,
      );
      expect(
        aceiteJaRepresentadoPorCorridaEncerrada(
          corridas: [corridaFechada],
          app: 'Uber',
          categoria: 'Comfort',
          eventoMs: 1798372860000,
        ),
        isFalse,
      );
    });

    test('não usa corrida sem fim registrado como prova de duplicidade', () {
      final semFim = corridaFechada.copiarCom(fimMs: 0);
      expect(
        aceiteJaRepresentadoPorCorridaEncerrada(
          corridas: [semFim],
          app: 'Uber',
          categoria: 'UberX',
          eventoMs: 1798372860000,
        ),
        isFalse,
      );
    });
  });

  group('proteção de fechamento contra callbacks antigos', () {
    test('tela final anterior ao fim persistido não pode reescrever corrida', () {
      final corrida = Corrida(
        data: '2026-12-27',
        hora: '12:00',
        valor: 20,
        origem: 'Uber',
        categoria: 'UberX',
        id: 'fechada',
        automatica: true,
        status: 'fechada',
        inicioMs: 1798372800000,
        fimMs: 1798373400000,
        atualizadaMs: 1798373400000,
      );

      expect(
        eventoAnteriorAoFechamento(
          corrida: corrida,
          eventoMs: 1798373300000,
        ),
        isTrue,
      );
      expect(
        eventoAnteriorAoFechamento(
          corrida: corrida,
          eventoMs: 1798373400000,
        ),
        isFalse,
      );
      expect(
        eventoAnteriorAoFechamento(
          corrida: corrida,
          eventoMs: 1798373500000,
        ),
        isFalse,
      );
    });
  });

  group('eventos de ciclo fora de ordem', () {
    test('sinal anterior ao último update é considerado obsoleto', () {
      final corrida = Corrida(
        data: '2026-12-27',
        hora: '12:00',
        valor: 20,
        origem: 'Uber',
        categoria: 'UberX',
        id: 'ativa',
        automatica: true,
        status: 'rascunho',
        inicioMs: 1798372800000,
        atualizadaMs: 1798373100000,
      );

      expect(
        eventoDeCicloObsoleto(
          corrida: corrida,
          eventoMs: 1798373000000,
        ),
        isTrue,
      );
      expect(
        eventoDeCicloObsoleto(
          corrida: corrida,
          eventoMs: 1798373100000,
        ),
        isFalse,
      );
      expect(
        eventoDeCicloObsoleto(
          corrida: corrida,
          eventoMs: 1798373200000,
        ),
        isFalse,
      );
    });
  });

  group('associação retroativa de OCR', () {
    Corrida corrida({
      required String id,
      required int inicioMs,
      String app = 'Uber',
      String categoria = 'UberX',
      bool valorDoCard = false,
      double valor = 0,
    }) => Corrida(
      data: '2026-12-27',
      hora: '12:00',
      valor: valor,
      origem: app,
      categoria: categoria,
      id: id,
      automatica: true,
      status: 'rascunho',
      inicioMs: inicioMs,
      valorDoCard: valorDoCard,
    );

    test('seleciona o aceite temporalmente mais próximo, não o último da lista', () {
      const base = 1798372800000;
      final maisAntiga = corrida(id: 'antiga', inicioMs: base + 8 * 60000);
      final maisProxima = corrida(id: 'proxima', inicioMs: base + 2 * 60000);

      final escolhida = selecionarCorridaParaCardAtrasado(
        corridas: [maisProxima, maisAntiga],
        app: 'Uber',
        categoria: 'UberX',
        quandoMs: base,
      );

      expect(escolhida?.id, 'proxima');
    });

    test('não cruza aplicativo nem categoria incompatível', () {
      const base = 1798372800000;
      final outraApp = corrida(
        id: '99',
        inicioMs: base + 1000,
        app: '99',
      );
      final outraCategoria = corrida(
        id: 'comfort',
        inicioMs: base + 2000,
        categoria: 'Comfort',
      );

      final escolhida = selecionarCorridaParaCardAtrasado(
        corridas: [outraApp, outraCategoria],
        app: 'Uber',
        categoria: 'UberX',
        quandoMs: base,
      );

      expect(escolhida, isNull);
    });

    test('reconhece OCR repetido de card já consumido', () {
      const base = 1798372800000;
      final consumida = corrida(
        id: 'consumida',
        inicioMs: base + 1000,
        valorDoCard: true,
        valor: 18.50,
      );

      expect(
        cardRetroativoJaAssociado(
          corridas: [consumida],
          app: 'Uber',
          categoria: 'UberX',
          valor: 18.50,
          quandoMs: base,
        ),
        isTrue,
      );
      expect(
        cardRetroativoJaAssociado(
          corridas: [consumida],
          app: 'Uber',
          categoria: 'UberX',
          valor: 19.00,
          quandoMs: base,
        ),
        isFalse,
      );
    });

    test('não reutiliza corrida que já recebeu valor de card', () {
      const base = 1798372800000;
      final consumida = corrida(
        id: 'consumida',
        inicioMs: base + 1000,
        valorDoCard: true,
        valor: 18.50,
      );

      final escolhida = selecionarCorridaParaCardAtrasado(
        corridas: [consumida],
        app: 'Uber',
        categoria: 'UberX',
        quandoMs: base,
      );

      expect(escolhida, isNull);
    });
  });

  group('ordenação de eventos', () {
    test('a ordenação mantém a ordem de chegada no mesmo timestamp', () {
      final instante = DateTime(2026, 12, 27, 12);
      final primeiro = EventoLeitura(
        quando: instante,
        pacote: 'com.ubercab.driver',
        textos: const ['primeiro'],
      );
      final segundo = EventoLeitura(
        quando: instante,
        pacote: 'com.ubercab.driver',
        textos: const ['segundo'],
      );
      final terceiro = EventoLeitura(
        quando: instante.subtract(const Duration(seconds: 1)),
        pacote: 'com.ubercab.driver',
        textos: const ['terceiro'],
      );

      final ordenados = ordenarEventosLeitura([
        primeiro,
        segundo,
        terceiro,
      ]);

      expect(
        ordenados.map((e) => e.textos.single).toList(),
        ['terceiro', 'primeiro', 'segundo'],
      );
    });
  });

  group('prova de oferta exclusiva no parser (v90)', () {
    test('um único botão Aceitar prova oferta exclusiva', () {
      final leitura = interpretarTela(
        'com.ubercab.driver',
        const ['Aceitar', 'R\$ 20,00', '10 min', '5 km', 'UberX'],
      );

      expect(leitura, isNotNull);
      final l = leitura!;
      expect(l.fase, FaseCorrida.oferta);
      expect(l.tipoOferta, 'exclusiva');
      expect(l.exclusivaProvada, isTrue);
    });

    test('selo Exclusivo isolado não prova que o card é único', () {
      final leitura = interpretarTela(
        'com.ubercab.driver',
        const ['Exclusivo', 'R\$ 20,00', '10 min', '5 km', 'UberX'],
      );

      expect(leitura, isNotNull);
      final l = leitura!;
      expect(l.tipoOferta, 'desconhecida');
      expect(l.exclusivaProvada, isFalse);
    });

    test('Selecionar impede prova exclusiva mesmo com Aceitar na tela', () {
      final leitura = interpretarTela(
        'com.ubercab.driver',
        const [
          'Aceitar',
          'R\$ 20,00',
          '10 min',
          '5 km',
          'Selecionar',
          'UberX',
        ],
      );

      expect(leitura, isNotNull);
      final l = leitura!;
      expect(l.exclusivaProvada, isFalse);
      expect(l.tipoOferta, 'radar');
    });

    test('dois cards com Aceitar não são classificados como exclusivos', () {
      final leitura = interpretarTela(
        'com.ubercab.driver',
        const [
          'Aceitar',
          'R\$ 20,00',
          '10 min',
          '5 km',
          'UberX',
          'Aceitar',
          'R\$ 35,00',
          '12 min',
          '7 km',
          'UberX',
        ],
      );

      expect(leitura, isNotNull);
      final l = leitura!;
      expect(l.exclusivaProvada, isFalse);
      expect(l.tipoOferta, isNot('exclusiva'));
    });

    test('marcador genérico de solicitação não vira exclusiva por fallback', () {
      final leitura = interpretarTela(
        'com.ubercab.driver',
        const [
          'Nova solicitação',
          'R\$ 20,00',
          '10 min',
          '5 km',
          'UberX',
        ],
      );

      expect(leitura, isNotNull);
      final l = leitura!;
      expect(l.exclusivaProvada, isFalse);
      expect(l.tipoOferta, 'desconhecida');
    });
  });

  group('isolamento e confiança no casamento', () {
    test('não considera retrato de outro aplicativo', () {
      final fila = FilaOfertas();
      fila.registrar(
        CardPendente(
          app: '99',
          quandoMs: 1000,
          valor: 35.00,
          kmIda: 8,
        ),
      );
      final escolhido = fila.escolherCasamento(
        const LeituraTela(
          app: 'Uber',
          fase: FaseCorrida.aceita,
          aceiteForte: true,
        ),
        2000,
      );
      expect(escolhido, isNull);
    });

    test('conflito explícito de categoria perde para categoria coincidente', () {
      final fila = FilaOfertas();
      fila.registrar(
        CardPendente(
          app: 'Uber',
          quandoMs: 1000,
          valor: 22.00,
          categoria: 'UberX',
        ),
      );
      fila.registrar(
        CardPendente(
          app: 'Uber',
          quandoMs: 25000,
          valor: 22.00,
          categoria: 'Comfort',
        ),
      );
      final escolhido = fila.escolherCasamento(
        const LeituraTela(
          app: 'Uber',
          fase: FaseCorrida.aceita,
          aceiteForte: true,
          categoria: 'UberX',
        ),
        26000,
      );
      expect(escolhido, isNotNull);
      expect(escolhido!.categoria, 'UberX');
    });


    test(
        'X e Y simultâneas na janela: aceite sem evidência não casa '
        'com nenhuma (ambíguo, sem herdar cycleId)', () {
      const aceiteMs = 1798372800000;
      final fila = FilaOfertas();
      fila.registrar(
        CardPendente(
          app: '99',
          quandoMs: aceiteMs - const Duration(minutes: 9).inMilliseconds,
          valor: 20.00,
          kmIda: 3,
          categoria: '99Pop',
        ),
      );
      fila.registrar(
        CardPendente(
          app: '99',
          quandoMs: aceiteMs - const Duration(minutes: 2).inMilliseconds,
          valor: 35.00,
          kmIda: 5,
          categoria: '99Pop',
        ),
      );
      final escolhido = fila.escolherCasamento(
        const LeituraTela(
          app: '99',
          fase: FaseCorrida.aceita,
          aceiteForte: true,
        ),
        aceiteMs,
      );
      expect(escolhido, isNull);
      expect(fila.ultimoCasamentoAmbiguo, isTrue);
    });

    test('X e Y simultâneas: evidência suficiente casa com a certa', () {
      const aceiteMs = 1798372800000;
      FilaOfertas filaComXY() {
        final fila = FilaOfertas();
        fila.registrar(
          CardPendente(
            app: '99',
            quandoMs: aceiteMs - const Duration(minutes: 9).inMilliseconds,
            valor: 20.00,
            kmIda: 3,
            categoria: '99Pop',
            notaPassageiro: 4.90,
          ),
        );
        fila.registrar(
          CardPendente(
            app: '99',
            quandoMs: aceiteMs - const Duration(minutes: 2).inMilliseconds,
            valor: 35.00,
            kmIda: 5,
            categoria: '99Pop',
            notaPassageiro: 4.70,
          ),
        );
        return fila;
      }

      // Nota coincidente só com X (a mais antiga): evidência
      // vence recência e casa com X, não com Y.
      final porNota = filaComXY();
      final escolhidoNota = porNota.escolherCasamento(
        const LeituraTela(
          app: '99',
          fase: FaseCorrida.aceita,
          aceiteForte: true,
          notaPassageiro: 4.90,
        ),
        aceiteMs,
      );
      expect(escolhidoNota?.valor, 20.00);
      expect(porNota.ultimoCasamentoAmbiguo, isFalse);

      // Valor exato comparável casa com Y.
      final porValor = filaComXY();
      final escolhidoValor = porValor.escolherCasamento(
        const LeituraTela(
          app: '99',
          fase: FaseCorrida.aceita,
          aceiteForte: true,
          valor: 35.00,
        ),
        aceiteMs,
      );
      expect(escolhidoValor?.valor, 35.00);
    });

    test(
        'placeholder sem valor segue sinal estrutural (v59), '
        'sem herdar valor', () {
      final fila = FilaOfertas();
      fila.registrar(CardPendente(app: 'Uber', quandoMs: 1000));
      final escolhido = fila.escolherCasamento(
        const LeituraTela(
          app: 'Uber',
          fase: FaseCorrida.aceita,
          aceiteForte: true,
        ),
        2000,
      );
      expect(escolhido, isNotNull);
      expect(escolhido!.valor, 0);
      expect(fila.ultimoCasamentoAmbiguo, isFalse);
    });

    test(
        'duas ofertas distintas em lista dentro de 10 s: '
        'proximidade não casa, aceite ambíguo', () {
      const aceiteMs = 1798372800000;
      final fila = FilaOfertas();
      // Lista: as duas coexistem na tela; a segunda ter sido
      // vista por último não prova substituição nem que o
      // toque foi nela.
      fila.registrar(
        CardPendente(
          app: '99',
          quandoMs: aceiteMs - 9000,
          valor: 20.00,
          kmIda: 3,
          categoria: '99Pop',
          tipoOferta: 'lista',
        ),
      );
      fila.registrar(
        CardPendente(
          app: '99',
          quandoMs: aceiteMs - 4000,
          valor: 35.00,
          kmIda: 5,
          categoria: '99Pop',
          tipoOferta: 'lista',
        ),
      );
      final escolhido = fila.escolherCasamento(
        const LeituraTela(
          app: '99',
          fase: FaseCorrida.aceita,
          aceiteForte: true,
        ),
        aceiteMs,
      );
      expect(escolhido, isNull);
      expect(fila.ultimoCasamentoAmbiguo, isTrue);
    });

    test(
        'exclusiva substituindo exclusiva dentro de 10 s casa '
        'na última exibida (v56 legítimo)', () {
      const aceiteMs = 1798372800000;
      final fila = FilaOfertas();
      // Sequência imediata só dispensa margem com prova
      // positiva de exclusiva (Aceitar/selo vistos), não com o
      // rótulo sozinho (integridade v90).
      fila.registrar(
        CardPendente(
          app: 'Uber',
          quandoMs: aceiteMs - 9000,
          valor: 20.00,
          kmIda: 3,
          categoria: 'UberX',
          tipoOferta: 'exclusiva',
          exclusivaProvada: true,
        ),
      );
      fila.registrar(
        CardPendente(
          app: 'Uber',
          quandoMs: aceiteMs - 4000,
          valor: 35.00,
          kmIda: 5,
          categoria: 'UberX',
          tipoOferta: 'exclusiva',
          exclusivaProvada: true,
        ),
      );
      final escolhido = fila.escolherCasamento(
        const LeituraTela(
          app: 'Uber',
          fase: FaseCorrida.aceita,
          aceiteForte: true,
        ),
        aceiteMs,
      );
      expect(escolhido?.valor, 35.00);
      expect(fila.ultimoCasamentoAmbiguo, isFalse);
    });

    test('pontuação abaixo do piso é ambíguo, não sem-retrato', () {
      const aceiteMs = 1798372800000;
      final fila = FilaOfertas();
      // Único candidato, mas categoria e nota conflitantes com
      // a tela de aceite derrubam a pontuação abaixo do piso.
      fila.registrar(
        CardPendente(
          app: 'Uber',
          quandoMs: aceiteMs - const Duration(minutes: 9).inMilliseconds,
          valor: 20.00,
          kmIda: 3,
          categoria: 'Comfort',
          notaPassageiro: 4.70,
        ),
      );
      final escolhido = fila.escolherCasamento(
        const LeituraTela(
          app: 'Uber',
          fase: FaseCorrida.aceita,
          aceiteForte: true,
          categoria: 'UberX',
          notaPassageiro: 4.90,
        ),
        aceiteMs,
      );
      expect(escolhido, isNull);
      expect(fila.ultimoCasamentoAmbiguo, isTrue);
    });

    test('nota do passageiro não entra na chave persistida', () {
      final card = CardPendente(
        app: 'Uber',
        quandoMs: 1000,
        valor: 22.00,
        notaPassageiro: 4.87,
      );
      expect(card.chaveRetrato.contains('4.87'), isFalse);
    });
  });

  group('janela temporal do casamento', () {
    test('não deixa card futuro distante vencer oferta anterior', () {
      const aceiteMs = 1798372800000;
      final fila = FilaOfertas();
      fila.registrar(
        CardPendente(
          app: 'Uber',
          quandoMs: aceiteMs - const Duration(minutes: 2).inMilliseconds,
          valor: 17.50,
          kmIda: 4.2,
        ),
      );
      fila.registrar(
        CardPendente(
          app: 'Uber',
          quandoMs: aceiteMs + const Duration(minutes: 2).inMilliseconds,
          valor: 29.90,
          kmIda: 8.1,
        ),
      );

      final escolhido = fila.escolherCasamento(
        const LeituraTela(
          app: 'Uber',
          fase: FaseCorrida.aceita,
          aceiteForte: true,
        ),
        aceiteMs,
      );

      expect(escolhido, isNotNull);
      expect(escolhido!.valor, 17.50);
    });

    test('não casa retrato com mais de 10 min de antecedência', () {
      const aceiteMs = 1798372800000;
      final fila = FilaOfertas();
      fila.registrar(
        CardPendente(
          app: 'Uber',
          quandoMs: aceiteMs -
              const Duration(minutes: 10, milliseconds: 1).inMilliseconds,
          valor: 17.50,
        ),
      );

      expect(
        fila.escolherCasamento(
          const LeituraTela(
            app: 'Uber',
            fase: FaseCorrida.aceita,
            aceiteForte: true,
          ),
          aceiteMs,
        ),
        isNull,
      );
    });

    test('não casa exclusivamente com retrato mais de 60 s no futuro', () {
      const aceiteMs = 1798372800000;
      final fila = FilaOfertas();
      fila.registrar(
        CardPendente(
          app: 'Uber',
          quandoMs: aceiteMs + const Duration(seconds: 61).inMilliseconds,
          valor: 29.90,
        ),
      );

      expect(
        fila.escolherCasamento(
          const LeituraTela(
            app: 'Uber',
            fase: FaseCorrida.aceita,
            aceiteForte: true,
          ),
          aceiteMs,
        ),
        isNull,
      );
    });

    test('aceita pequena diferença positiva entre capturas', () {
      const aceiteMs = 1798372800000;
      final fila = FilaOfertas();
      fila.registrar(
        CardPendente(
          app: 'Uber',
          quandoMs: aceiteMs + const Duration(seconds: 30).inMilliseconds,
          valor: 19.90,
        ),
      );

      expect(
        fila.escolherCasamento(
          const LeituraTela(
            app: 'Uber',
            fase: FaseCorrida.aceita,
            aceiteForte: true,
          ),
          aceiteMs,
        )?.valor,
        19.90,
      );
    });
  });

  group('prioridade no casamento do aceite', () {
    test('retrato com valor vence placeholder vazio mais recente', () {
      final fila = FilaOfertas();
      fila.registrar(
        CardPendente(
          app: 'Uber',
          quandoMs: 1000,
          valor: 22.40,
          kmIda: 7.1,
          categoria: 'UberX',
        ),
      );
      fila.registrar(
        CardPendente(
          app: 'Uber',
          quandoMs: 290000,
        ),
      );

      final escolhido = fila.escolherCasamento(
        const LeituraTela(
          app: 'Uber',
          fase: FaseCorrida.aceita,
          aceiteForte: true,
        ),
        300000,
      );

      expect(escolhido, isNotNull);
      expect(escolhido!.valor, 22.40);
      expect(escolhido.categoria, 'UberX');
    });
  });

  group('deduplicação de placeholders sem dados', () {
    test('usa 10 segundos para reconhecer uma nova aparição vazia', () {
      final fila = FilaOfertas();
      expect(
        fila.registrar(CardPendente(app: 'Uber', quandoMs: 1000)),
        isTrue,
      );
      expect(
        fila.registrar(CardPendente(app: 'Uber', quandoMs: 6000)),
        isFalse,
      );
      expect(
        fila.registrar(CardPendente(app: 'Uber', quandoMs: 12000)),
        isTrue,
      );
    });

    test('considera nova aparição exatamente aos 10 segundos', () {
      final fila = FilaOfertas();
      expect(
        fila.registrar(CardPendente(app: '99', quandoMs: 1000)),
        isTrue,
      );
      expect(
        fila.registrar(CardPendente(app: '99', quandoMs: 11000)),
        isTrue,
      );
    });

    test('mantém 60 segundos para cards com dados de identidade', () {
      final fila = FilaOfertas();
      expect(
        fila.registrar(
          CardPendente(
            app: 'Uber',
            quandoMs: 1000,
            valor: 18.50,
            kmIda: 5.2,
          ),
        ),
        isTrue,
      );
      expect(
        fila.registrar(
          CardPendente(
            app: 'Uber',
            quandoMs: 12000,
            valor: 18.50,
            kmIda: 5.2,
          ),
        ),
        isFalse,
      );
    });

    test('não confunde cards com mesmo valor/km e categoria diferente', () {
      final fila = FilaOfertas();
      expect(
        fila.registrar(
          CardPendente(
            app: 'Uber',
            quandoMs: 1000,
            valor: 18.50,
            kmIda: 5.2,
            categoria: 'UberX',
            tempoMin: 12,
          ),
        ),
        isTrue,
      );
      expect(
        fila.registrar(
          CardPendente(
            app: 'Uber',
            quandoMs: 12000,
            valor: 18.50,
            kmIda: 5.2,
            categoria: 'Comfort',
            tempoMin: 18,
          ),
        ),
        isTrue,
      );
      expect(fila.values, hasLength(2));
    });

    test('OCR enriquecido não conta novamente o mesmo retrato', () {
      final fila = FilaOfertas();
      expect(
        fila.registrar(
          CardPendente(
            app: 'Uber',
            quandoMs: 1000,
            valor: 18.50,
            kmIda: 5.2,
          ),
        ),
        isTrue,
      );
      expect(
        fila.registrar(
          CardPendente(
            app: 'Uber',
            quandoMs: 12000,
            valor: 18.50,
            kmIda: 5.2,
            categoria: 'UberX',
            tempoMin: 12,
          ),
        ),
        isFalse,
      );
      expect(fila.values, hasLength(1));
    });

    test('remove placeholder quando chega identidade parcial sem preço', () {
      final fila = FilaOfertas();
      expect(
        fila.registrar(CardPendente(app: '99', quandoMs: 1000)),
        isTrue,
      );
      expect(
        fila.registrar(
          CardPendente(
            app: '99',
            quandoMs: 5000,
            kmIda: 4.3,
            tempoMin: 11,
          ),
        ),
        isTrue,
      );
      expect(fila.values, hasLength(1));
      expect(fila.values.single.valor, 0);
      expect(fila.values.single.kmIda, 4.3);
    });

    test('preserva dois retratos parciais com quilometragens distintas', () {
      final fila = FilaOfertas();
      expect(
        fila.registrar(
          CardPendente(
            app: '99',
            quandoMs: 1000,
            kmIda: 4.3,
            tempoMin: 11,
          ),
        ),
        isTrue,
      );
      expect(
        fila.registrar(
          CardPendente(
            app: '99',
            quandoMs: 5000,
            kmIda: 8.1,
            tempoMin: 20,
          ),
        ),
        isTrue,
      );
      expect(fila.values, hasLength(2));
    });

    test('expira somente depois de completar 30 minutos', () {
      final fila = FilaOfertas();
      fila.registrar(
        CardPendente(
          app: 'Uber',
          quandoMs: 1000,
          valor: 18.50,
          kmIda: 5,
        ),
      );

      expect(
        fila.expirar(1000 + const Duration(minutes: 30).inMilliseconds),
        0,
      );
      expect(
        fila.expirar(
          1000 + const Duration(minutes: 30, milliseconds: 1).inMilliseconds,
        ),
        1,
      );
    });

    test('expiração expõe retratos removidos para auditoria', () {
      final fila = FilaOfertas();
      fila.registrar(
        CardPendente(
          app: 'Uber',
          quandoMs: 1000,
          tipoOferta: 'estrutural',
        ),
      );

      expect(
        fila.expirar(1000 + const Duration(minutes: 31).inMilliseconds),
        1,
      );
      expect(fila.retratosExpiradosUltimaChamada, hasLength(1));
      expect(
        fila.retratosExpiradosUltimaChamada.single.tipoOferta,
        'estrutural',
      );
    });

    test('limita a tres placeholders vazios por aplicativo', () {
      final fila = FilaOfertas();
      for (var i = 0; i < 8; i++) {
        expect(
          fila.registrar(
            CardPendente(
              app: 'Uber',
              quandoMs: i * 11000,
            ),
          ),
          isTrue,
        );
      }
      expect(fila.values, hasLength(3));
      expect(
        fila.values.map((c) => c.quandoMs).toSet(),
        {55000, 66000, 77000},
      );
    });

    test('limite de placeholders não remove retratos com identidade', () {
      final fila = FilaOfertas();
      fila.registrar(
        CardPendente(
          app: 'Uber',
          quandoMs: 1000,
          valor: 16.50,
          kmIda: 4.2,
        ),
      );
      for (var i = 0; i < 6; i++) {
        fila.registrar(
          CardPendente(
            app: 'Uber',
            quandoMs: 20000 + i * 11000,
          ),
        );
      }
      expect(fila.values.where((c) => c.valor > 0), hasLength(1));
      expect(fila.values.where((c) => c.semDadosDeIdentidade), hasLength(3));
      expect(fila.values, hasLength(4));
    });
  });
  group('enriquecimento da mesma captura', () {
    test('OCR completa lacunas sem criar segundo retrato nem trocar cycleId', () {
      final fila = FilaOfertas();
      final arvore = CardPendente(
        app: 'Uber',
        quandoMs: 1000,
        categoria: 'UberX',
        valor: 24.50,
        cycleId: 'cycle-original',
        captureId: 'capture-compartilhado',
      );
      final ocr = CardPendente(
        app: 'Uber',
        quandoMs: 1200,
        categoria: 'UberX',
        valor: 24.50,
        kmIda: 2.1,
        kmDestino: 8.4,
        tempoMin: 22,
        tempoIdaMin: 5,
        bairroEmbarque: 'Centro',
        bairroDestino: 'Cambuí',
        lidoDaTela: true,
        cycleId: 'cycle-nao-deve-substituir',
        captureId: 'capture-compartilhado',
      );

      expect(fila.registrar(arvore), isTrue);
      expect(fila.registrar(ocr), isFalse);
      expect(fila.values, hasLength(1));
      final combinado = fila.values.single;
      expect(combinado.valor, 24.50);
      expect(combinado.kmIda, 2.1);
      expect(combinado.kmDestino, 8.4);
      expect(combinado.tempoMin, 22);
      expect(combinado.tempoIdaMin, 5);
      expect(combinado.bairroEmbarque, 'Centro');
      expect(combinado.bairroDestino, 'Cambuí');
      expect(combinado.lidoDaTela, isTrue);
      expect(combinado.cycleId, 'cycle-original');
      expect(combinado.captureId, 'capture-compartilhado');
      expect(combinado.extracaoAmbigua, isFalse);
      expect(fila.retratosContados, 1);
    });

    test('conflito do OCR não sobrescreve valor já conhecido', () {
      final fila = FilaOfertas();
      fila.registrar(CardPendente(
        app: 'Uber',
        quandoMs: 1000,
        valor: 24.50,
        cycleId: 'cycle-original',
        captureId: 'capture-conflito',
      ));
      fila.registrar(CardPendente(
        app: 'Uber',
        quandoMs: 1200,
        valor: 42.00,
        kmDestino: 8.4,
        lidoDaTela: true,
        cycleId: 'cycle-ocr',
        captureId: 'capture-conflito',
      ));
      expect(fila.values, hasLength(1));
      expect(fila.values.single.valor, 24.50);
      expect(fila.values.single.kmDestino, 8.4);
      expect(fila.values.single.extracaoAmbigua, isTrue);
      expect(fila.values.single.cycleId, 'cycle-original');
    });
  });


}
