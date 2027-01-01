import 'dart:convert';

import 'package:flutter/services.dart';

import '../models/lancamento.dart';
import 'detector_oferta.dart';
import 'motor_v3_invariantes.dart';
import 'motor_v3_regras.dart';
import 'rastreio_ciclo.dart';
import 'taxonomia_falha.dart';
import 'orcamento.dart' show parseNum;

export 'detector_oferta.dart';
export 'motor_v3_invariantes.dart';
export 'motor_v3_regras.dart';
export 'rastreio_ciclo.dart';
export 'taxonomia_falha.dart';
import 'repository.dart';
import 'rota.dart' show buscarSugestoes;

part 'leitura_parser.dart';
part 'leitura_filas.dart';
part 'leitura_servico.dart';

/// Leitura de corrida aceita (v14) — SOMENTE REGISTRO.
///
/// v62 (Marcus 26/12 09:22, "sem máscara no processo, descarta
/// o sensível depois"): o pipeline interno enxerga a tela
/// inteira SEM mascarar antes de classificar/extrair — máscara
/// antes da leitura já comeu linha composta e valor real.
/// Extrai só o útil (valor/km/tempo/categoria/bairro/cidade/
/// UF/fase); nome de passageiro e endereço completo são
/// descartados logo após o uso e NUNCA gravados em registro,
/// log compartilhado, banco ou nuvem. Máscara é regra de
/// armazenamento/saída (fila, log, registro), não de leitura.
/// Depurador temporário continua exceção local com prazo.
/// Nunca clique/aceite/recusa.
///
/// v40 (regra do Marcus, 24/12): valor e todas as informações
/// vêm sempre no PRIMEIRO CARD (oferta/aceite); a tela pós-corrida
/// serve só pra ver o tempo. O card vira pendente e só se confirma
/// como corrida com o aceite/fase seguinte — oferta recusada ou
/// expirada nunca vira registro. Se o layout mudar e nada casar,
/// o parser devolve null e nada quebra.
///
/// v44 (aprovado pelo Marcus 24/12): quando o card/lista aparece
/// e a árvore vem SEM valor (lista da 99 é Flutter sem semântica,
/// 0 textos no dump), o serviço nativo captura a tela em memória
/// (takeScreenshot, Android 11+), lê com OCR no aparelho.
/// v65 (Marcus 11:33, confirmado sabendo do sensível): a
/// última imagem coletada fica só local e temporária (30 min)
/// pro botão de feedback — anexada ao toque, sem prévia,
/// apagada após montar o envio ou expirar. Nunca nuvem/banco
/// sem o toque dele; log continua sem imagem/texto bruto. As linhas filtradas chegam aqui
/// com o marcador 'valor lido da tela' e passam pelo mesmo
/// parser, com validação de plausibilidade: OCR duvidoso vira
/// valor pendente editável, nunca inventado. Árvore com valor
/// não captura nada.
enum FaseCorrida { oferta, aceita, andamento, encerrada }

class LeituraTela {
  final String app; // 'Uber' | '99'
  final FaseCorrida fase;
  final String categoria; // v21: Comfort/UberX/99Pop/99Plus/Black ou ''
  final double valor;
  final double kmIda;
  final double kmDestino;
  final int tempoMin;
  // v60: tempo estimado de ida ao passageiro (card).
  final int tempoIdaMin;
  final int paradas;
  final String bairroEmbarque;
  final String cidadeEmbarque;
  final String ufEmbarque;
  final String bairroDestino;
  final String cidadeDestino;
  final String ufDestino;
  // Bairros das paradas lidos nesta tela ("Bairro, Cidade - UF").
  final List<String> bairrosParadas;
  // v27: sinal fraco de andamento (km/h, aviso de gravação) só
  // atualiza corrida já aberta na sessão — nunca cria sozinho.
  final bool fraca;
  // v42: lista de opções (99 "opções de corridas") traz mais de
  // uma corrida na mesma tela — candidatos na ordem da tela.
  // >1 = ambíguo: valor provisório é o primeiro, marcado
  // reajuste a confirmar até ele corrigir/confirmar.
  final List<double> valoresCandidatos;
  // v43 (rua 24/12 17:50): "Cheguei" é fase de embarque da
  // corrida já aceita, não aceite novo — não fecha a anterior
  // nem nasce outra; só atualiza a aberta (ou cria se o aceite
  // foi perdido).
  final bool embarque;
  // v43: toast "Corrida aceita" inequívoco. Aceite forte novo
  // com corrida anterior já em andamento = encadeamento: a
  // anterior fecha marcada e a nova nasce separada (17:42 e
  // 18:05 fundiram numa só porque só o card/20min separavam).
  final bool aceiteForte;
  // v43: lista da 99 é Flutter (broad_order_container) sem
  // semântica exposta: nenhum texto/valor na árvore de
  // acessibilidade (dump 18:04:47, 0 textos). O sinal
  // estrutural vira card pendente sem valor — presença
  // registrada, valor pendente editável, nunca inventado.
  final bool cardSemTexto;
  // v44: linhas vieram de captura + OCR do card (marcador
  // nativo 'valor lido da tela'), não da árvore.
  final bool lidoDaTela;
  // v56: tipo da oferta — 'exclusiva' (Aceitar provado na
  // tela), 'radar' (Uber, Selecionar: selecionar NÃO é
  // aceitar), 'lista' (99, Escolher/opções), 'agendada',
  // 'estrutural', 'desconhecida' (card sem prova de tipo:
  // ausência de marcador NÃO vira exclusiva) ou '' fora de
  // oferta.
  final String tipoOferta;
  // Prova positiva de oferta única: SOMENTE selo Exclusivo
  // explícito com valor e tempo/km, sem Selecionar/Escolher.
  // Botão Aceitar sozinho NÃO prova (reauditoria 2).
  // Só isto dispensa margem na sequência imediata; tipo
  // 'exclusiva' legado/manual sem a prova não dispensa.
  final bool exclusivaProvada;
  // Captura que gerou esta leitura (alta entropia, sem PII).
  final String captureId;
  // Origem da identidade declarada pelo nativo no payload
  // (Java->Dart): 'card', 'intencao-aceite' ou
  // 'encerrada-sem-card' (cunhadas sem card provado); ''
  // legado/sem carimbo. Nunca inventada no Dart.
  final String origemIdentidade;
  // v61 agendada (referência 26/12): candidato separado;
  // aceitar grava agendamento, ganho só no embarque real.
  final bool agendada;
  final bool agendadaAceita;
  final bool agendadaCancelada;
  // 30/12 (Harley): cancelamento/no-show de corrida COMUM
  // (não agendada) — passageiro não apareceu/compareceu com
  // desfecho visto, ou corrida/viagem cancelada. Valor da
  // leitura é só a taxa de cancelamento (0 sem taxa vista);
  // o valor integral do card nunca é ganho aqui.
  final bool cancelamento;
  // 30/12: encerrada de CONSULTA (ganhos/última viagem
  // revisitada) não é desfecho de corrida nova: sem aceite/
  // rascunho prévio, não confirma card pendente (fantasma).
  // Encerrada de desfecho (finalizada/como foi/você ganhou)
  // continua fechando/confirmando como antes.
  final bool encerradaConsulta;
  final int horarioAgendadoMs;
  // v62 (Marcus 09:32): nota/selos do passageiro sao so
  // chave de comparacao candidato x aceite — nao identificam
  // nem persistem; descartados apos o casamento.
  final double notaPassageiro;
  final int viagensPassageiro;
  final bool passageiroVerificado;
  // v64: valor final de rotulo inequivoco (voce ganhou/
  // ganhos da viagem/corrida) vence divergencia grande;
  // secao ultima viagem (onde total do dia se infiltra)
  // nao vence sem confirmar.
  final bool valorFinalInequivoco;
  // 30/12 extracao contextual: km/tempo sem contexto em
  // excesso (>2) nao ganha dono por posicao; campo fica
  // pendente e a leitura nasce ambigua/conferir.
  final bool extracaoAmbigua;
  // Valor fora da faixa plausível valor×km/tempo em QUALQUER
  // fonte (árvore ou OCR): nasce conferir, fora do bruto,
  // editável — nunca confirmado (Harley v90 R$ 370,51/0,5 km).
  final bool valorImplausivel;
  // Tela com vários cards delimitados: cada segmento é um
  // card com identidade estrutural própria (segmento+captura);
  // a leitura principal não atribui campos ao primeiro.
  final List<LeituraTela> cardsSegmentados;
  const LeituraTela({
    required this.app,
    required this.fase,
    this.fraca = false,
    this.categoria = '',
    this.valor = 0,
    this.kmIda = 0,
    this.kmDestino = 0,
    this.tempoMin = 0,
    this.tempoIdaMin = 0,
    this.paradas = 0,
    this.bairroEmbarque = '',
    this.cidadeEmbarque = '',
    this.ufEmbarque = '',
    this.bairroDestino = '',
    this.cidadeDestino = '',
    this.ufDestino = '',
    this.bairrosParadas = const [],
    this.valoresCandidatos = const [],
    this.embarque = false,
    this.aceiteForte = false,
    this.cardSemTexto = false,
    this.lidoDaTela = false,
    this.tipoOferta = '',
    this.exclusivaProvada = false,
    this.captureId = '',
    this.origemIdentidade = '',
    this.agendada = false,
    this.agendadaAceita = false,
    this.agendadaCancelada = false,
    this.cancelamento = false,
    this.encerradaConsulta = false,
    this.horarioAgendadoMs = 0,
    this.notaPassageiro = 0,
    this.viagensPassageiro = 0,
    this.passageiroVerificado = false,
    this.valorFinalInequivoco = false,
    this.extracaoAmbigua = false,
    this.valorImplausivel = false,
    this.cardsSegmentados = const [],
  });
  bool get cardAmbiguo => valoresCandidatos.length > 1;
}

class EventoLeitura {
  final DateTime quando;
  final String pacote;
  final List<String> textos;
  // Identidade da captura (nativo fornece; vazio = Dart gera
  // uma vez ao processar). Reprocessar a MESMA captura com o
  // mesmo captureId não ressuscita retrato consumido
  // (tombstone por captureId). Sem PII.
  final String captureId;
  // Origem da identidade do payload nativo ('card',
  // 'intencao-aceite', 'encerrada-sem-card'); '' = legado
  // sem carimbo (identidade nao provada).
  final String origemIdentidade;
  const EventoLeitura({
    required this.quando,
    required this.pacote,
    required this.textos,
    this.captureId = '',
    this.origemIdentidade = '',
  });
}

String? appDoPacote(String pacote) {
  final p = pacote.toLowerCase();
  if (p.contains('ubercab.driver') || p == 'com.ubercab.driver') return 'Uber';
  // v25: pacote real do 99 Motorista e Entregador (Play Store)
  // e com.app99.driver; taxis99/didiglobal ficam por compatibilidade.
  if (p == 'com.app99.driver' ||
      p.contains('taxis99') ||
      p.contains('didiglobal.driver')) {
    return '99';
  }
  if (p.contains('uber')) return 'Uber';
  return null;
}

String _norm(String s) => s
    .toLowerCase()
    .replaceAll(RegExp(r'[áàâã]'), 'a')
    .replaceAll(RegExp(r'[éê]'), 'e')
    .replaceAll(RegExp(r'[í]'), 'i')
    .replaceAll(RegExp(r'[óôõ]'), 'o')
    .replaceAll(RegExp(r'[ú]'), 'u')
    .replaceAll('ç', 'c')
    .trim();

bool _contem(List<String> linhas, List<String> chaves) =>
    linhas.any((l) => chaves.any((c) => l.contains(c)));

/// Máscara de SAÍDA (v62): aplicada só ao que vai ser gravado/
/// compartilhado (log, fila, registro) — nunca antes de
/// classificar/extrair. Endereço e nome não saem; linhas com
/// R$/km/min/parada ficam (diagnóstico do parser).
String mascararLinha(String linha) {
  // v61: linha composta com R$/km/min ("R$ 37,08, 16.6 km
  // Comfort", card real Uber 26/12 07:53) é isenta da queda
  // do filtro anti-endereço — ", 16" casava com número de
  // endereço e a oferta virava sem-fase. Filtro mascara o
  // trecho pessoal e preserva o sinal, nos dois lados.
  bool sinalCorrida(String t) =>
      RegExp(r'r\$\s*\d', caseSensitive: false).hasMatch(t) ||
      RegExp(r'\d+(?:[.,]\d+)?\s*(?:km|min)\b').hasMatch(_norm(t));
  String sanitizarComposta(String t) {
    var saida = t.trim();
    final sinal = RegExp(
      r'(r\$\s*\d|\d+(?:[.,]\d+)?\s*(?:km|min)\b)',
      caseSensitive: false,
    ).firstMatch(saida);
    if (RegExp(
          r'\b(rua|avenida|av\.|rodovia|estrada|alameda|travessa)\b',
        ).hasMatch(_norm(saida)) &&
        sinal != null &&
        sinal.start > 0) {
      saida = saida.substring(sinal.start).trim();
    }
    final rua = RegExp(
      r'\b(rua|avenida|av\.|rodovia|estrada|alameda|travessa)\b',
      caseSensitive: false,
    ).firstMatch(saida);
    if (rua != null &&
        rua.start > 0 &&
        sinalCorrida(saida.substring(0, rua.start))) {
      saida = saida
          .substring(0, rua.start)
          .replaceAll(RegExp(r'[\s,•|\-]+$'), '')
          .trim();
    }
    if (RegExp(
      r'^(saida|embarque|destino|coleta|entrega)\s*:',
    ).hasMatch(_norm(saida))) {
      final s2 = RegExp(
        r'(r\$\s*\d.*|\d+(?:[.,]\d+)?\s*(?:km|min)\b.*)',
        caseSensitive: false,
      ).firstMatch(saida);
      if (s2 != null) saida = s2.group(1)!.trim();
    }
    return saida;
  }

  // v21 PRIVACIDADE: "Destino de <nome>" vazava o nome no log.
  // v61: também "Encontro com <nome>" (Uber); sufixo com
  // km/min/R$ sobrevive à máscara.
  final rotuloNome = RegExp(
    r'^(destino|embarque|coleta|entrega)\s+de\s+.+?(?=\s*[•|]\s*(?:\d|r\$)|$)',
    caseSensitive: false,
  ).firstMatch(linha.trim());
  if (rotuloNome != null) {
    final rotulo = rotuloNome.group(1)!;
    final resto = linha.trim().substring(rotuloNome.end).trim();
    return '${rotulo[0].toUpperCase()}${rotulo.substring(1).toLowerCase()}'
        ' de [nome]${resto.isEmpty ? '' : ' $resto'}';
  }
  final encontro = RegExp(
    r'^(encontro)\s+com\s+.+?(?=\s*[•|]\s*(?:\d|r\$)|$)',
    caseSensitive: false,
  ).firstMatch(linha.trim());
  if (encontro != null) {
    final resto = linha.trim().substring(encontro.end).trim();
    return 'Encontro com [nome]${resto.isEmpty ? '' : ' $resto'}';
  }
  if (RegExp(
    r'compartilhad[oa] com\s+\S',
    caseSensitive: false,
  ).hasMatch(linha)) {
    return linha.replaceAll(
      RegExp(
        r'(compartilhad[oa] com)\s+.+?(?=\s*[•|]\s*(?:\d|r\$)|$)',
        caseSensitive: false,
      ),
      r'$1 [nome]',
    );
  }
  if (RegExp(
    r'^passageiro\s*:\s*\S',
    caseSensitive: false,
  ).hasMatch(linha.trim())) {
    return 'Passageiro: [nome]';
  }
  final l = _norm(linha);
  final ehLocalValidado = RegExp(
    r'^[^,]+,\s*[^,]+ - [A-Z]{2}$',
  ).hasMatch(linha.trim());
  final pareceEndereco =
      RegExp(
        r'\b(rua|avenida|av\.|rodovia|estrada|alameda|travessa)\b',
      ).hasMatch(l) ||
      RegExp(r'^(r\.|rod\.|av\.)\s').hasMatch(l) ||
      RegExp(
        r'^(saida|embarque|destino|coleta|entrega)\s*:\s*\S',
      ).hasMatch(l) ||
      RegExp(r',\s*\d{1,6}\b').hasMatch(linha) ||
      // v68 (feedback 16:39): endereco OCR "<logradouro>, s/n -
      // <bairro>" escapava — sem prefixo de rua, 1 virgula, e
      // "parada" no nome casava palavra de interesse no Java.
      RegExp(r',\s*s/n\b', caseSensitive: false).hasMatch(linha) ||
      (','.allMatches(linha).length >= 2 &&
          !l.contains('r\$') &&
          !l.contains('km') &&
          !l.contains('min'));
  if (!ehLocalValidado && pareceEndereco) {
    if (!sinalCorrida(linha)) return '[endereco oculto]';
    final limpa = sanitizarComposta(linha);
    if (limpa.isEmpty ||
        !sinalCorrida(limpa) ||
        RegExp(
          r'\b(rua|avenida|av\.|rodovia|estrada|alameda|travessa)\b',
        ).hasMatch(_norm(limpa)) ||
        RegExp(r',\s+\d{1,6}\s*$').hasMatch(limpa)) {
      return '[endereco oculto]';
    }
    return limpa.replaceAll(RegExp(r'\b\d{7,}\b'), '***');
  }
  if (!l.contains('r\$') &&
      !l.contains('km') &&
      !l.contains('min') &&
      !l.contains('parada') &&
      RegExp(
        r'^[A-ZÀ-Ú][a-zà-ú]+( [A-ZÀ-Ú][a-zà-ú]+){1,2}$',
      ).hasMatch(linha.trim())) {
    return '[nome oculto]';
  }
  return linha.replaceAll(RegExp(r'\b\d{7,}\b'), '***');
}
