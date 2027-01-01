import 'dart:ui';

/// Especificação visual das notificações do leitor (v47/v49),
/// espelhando NotificacoesLeitor.java — mudar um lado exige
/// mudar o outro; test/v47_test.dart e test/v49_test.dart
/// conferem contraste e direção (oposta/estado).
///
/// Persistente só existe com o monitoramento LIGADO
/// (30/12/2026): desligado = nenhuma notificação do leitor,
/// nem persistente "desligado". O estado desligado abaixo
/// descreve só símbolo/cor do estado na Conta e o contraste
/// histórico — nunca é postado na gaveta. Ligado: ●
/// verde/azul (daltonismo azul). Nunca só cor.
/// "Corrida anotada": corpo em cor oposta ao tema vigente
/// (pedido do Marcus, 24/12), incluindo troca automática
/// claro/escuro pelo relógio (06h–18h claro).
class CoresNotificacao {
  const CoresNotificacao(this.fundo, this.titulo, this.texto, this.destaque);
  final Color fundo;
  final Color titulo;
  final Color texto;
  final Color destaque;
}

/// Cores da "Corrida anotada": brilho contrário ao vigente.
/// [appEscuro] true -> notificação clara; false -> escura.
CoresNotificacao coresAnotadaOposta(String paleta, bool appEscuro) {
  switch (paleta) {
    case 'azul_noite':
      return appEscuro
          ? const CoresNotificacao(Color(0xFFEEF4FB), Color(0xFF10233A),
              Color(0xFF4E637C), Color(0xFF0B5FA5))
          : const CoresNotificacao(Color(0xFF0B1220), Color(0xFFEAF2FF),
              Color(0xFF9DB2CC), Color(0xFF5EB1FF));
    case 'ambar':
      return appEscuro
          ? const CoresNotificacao(Color(0xFFFBF3E4), Color(0xFF2B1D08),
              Color(0xFF6E5A3E), Color(0xFF9A5B00))
          : const CoresNotificacao(Color(0xFF171208), Color(0xFFFFF3E0),
              Color(0xFFC9B294), Color(0xFFFFB340));
    case 'grafite':
      return appEscuro
          ? const CoresNotificacao(Color(0xFFF2F2F3), Color(0xFF17191D),
              Color(0xFF5A5E66), Color(0xFF2B2F36))
          : const CoresNotificacao(Color(0xFF101114), Color(0xFFF2F3F5),
              Color(0xFFA7ABB3), Color(0xFFE8EAED));
    case 'daltonismo':
      return appEscuro
          ? const CoresNotificacao(Color(0xFFF4F7F9), Color(0xFF12202B),
              Color(0xFF4E5E6E), Color(0xFF0072B2))
          : const CoresNotificacao(Color(0xFF101418), Color(0xFFF2F5F7),
              Color(0xFFA9B6C2), Color(0xFF56B4E9));
    case 'alto_contraste':
      return appEscuro
          ? const CoresNotificacao(Color(0xFFFFFFFF), Color(0xFF000000),
              Color(0xFF262626), Color(0xFF0000CC))
          : const CoresNotificacao(Color(0xFF000000), Color(0xFFFFFFFF),
              Color(0xFFE8E8E8), Color(0xFFFFD700));
    default: // padrao
      return appEscuro
          ? const CoresNotificacao(Color(0xFFF4F7F7), Color(0xFF12202B),
              Color(0xFF5B6B7A), Color(0xFF0A7A63))
          : const CoresNotificacao(Color(0xFF0F1115), Color(0xFFEDF5FF),
              Color(0xFF9AA9B9), Color(0xFF18D6B0));
  }
}

/// Estado visual da persistente (v49: formato limpo padrão
/// do Android, sem caixa interna nem botão no corpo — uma
/// ação só, título com símbolo e cor de estado no acento).
class EstadoNotificacao {
  const EstadoNotificacao({
    required this.simbolo,
    required this.titulo,
    required this.acao,
    required this.corSimbolo,
  });
  final String simbolo;
  final String titulo;
  final String acao;

  /// Cor do acento (small icon) por estado/paleta/tema.
  final Color corSimbolo;
}

EstadoNotificacao estadoPersistente({
  required bool ligado,
  required String paleta,
  required bool appEscuro,
}) {
  final Color simbolo = switch (paleta) {
    'daltonismo' => ligado
        ? (appEscuro ? const Color(0xFF56B4E9) : const Color(0xFF0072B2))
        : (appEscuro ? const Color(0xFFE69F00) : const Color(0xFFB34A00)),
    'alto_contraste' => ligado
        ? (appEscuro ? const Color(0xFF00E676) : const Color(0xFF006400))
        : (appEscuro ? const Color(0xFFFFD700) : const Color(0xFF8A6D00)),
    _ => ligado
        ? (appEscuro ? const Color(0xFF18D6B0) : const Color(0xFF0A7A63))
        : (appEscuro ? const Color(0xFFFFB340) : const Color(0xFF9A5B00)),
  };
  return EstadoNotificacao(
    simbolo: ligado ? '●' : '○',
    titulo: ligado ? 'Monitoramento ligado' : 'Monitoramento desligado',
    acao: ligado ? 'Desligar monitoramento' : 'Ligar monitoramento',
    corSimbolo: simbolo,
  );
}
