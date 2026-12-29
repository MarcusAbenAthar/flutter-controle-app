/// Semáforo de qualidade da corrida (opcional, configurável).
///
/// Verde: aceita. Amarelo: pensa. Vermelho: recusa.
/// Critério principal: R$/km líquido do custo do motorista.
/// Limiares são do motorista, nunca fixos nos números de outro.
enum Semaforo { verde, amarelo, vermelho, semDados }

class LimiaresSemaforo {
  const LimiaresSemaforo({
    this.verdeMinimoPorKm = 2.0,
    this.amareloMinimoPorKm = 1.4,
  });

  /// A partir daqui, verde.
  final double verdeMinimoPorKm;

  /// A partir daqui (e abaixo do verde), amarelo. Abaixo, vermelho.
  final double amareloMinimoPorKm;

  bool get valido =>
      verdeMinimoPorKm > amareloMinimoPorKm && amareloMinimoPorKm > 0;
}

class AvaliacaoSemaforo {
  const AvaliacaoSemaforo(this.semaforo, this.liquidoPorKm);
  final Semaforo semaforo;

  /// R$/km depois do custo do motorista; null sem dados suficientes.
  final double? liquidoPorKm;
}

/// Avalia uma oferta. [valor] e [km] do card; [custoPorKm] do motorista.
/// Sem valor ou km válidos, não inventa: semDados.
AvaliacaoSemaforo avaliarCorrida({
  required double? valor,
  required double? km,
  required double custoPorKm,
  LimiaresSemaforo limiares = const LimiaresSemaforo(),
}) {
  if (valor == null || km == null || valor <= 0 || km <= 0) {
    return const AvaliacaoSemaforo(Semaforo.semDados, null);
  }
  final liquido = valor / km - custoPorKm;
  if (liquido >= limiares.verdeMinimoPorKm) {
    return AvaliacaoSemaforo(Semaforo.verde, liquido);
  }
  if (liquido >= limiares.amareloMinimoPorKm) {
    return AvaliacaoSemaforo(Semaforo.amarelo, liquido);
  }
  return AvaliacaoSemaforo(Semaforo.vermelho, liquido);
}
