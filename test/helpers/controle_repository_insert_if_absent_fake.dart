import 'package:controle/models/lancamento.dart';
import 'package:controle/services/repository.dart';

/// Implementações insert-if-absent para repositórios fake dos testes.
///
/// Mantém a mesma identidade usada pelo LocalRepository:
/// - lançamento e fechamento: data;
/// - corrida: id, sessaoId ou chaveDedupe.
///
/// A fila serializa chamadas concorrentes a estes métodos no fake, para
/// que duas restaurações simultâneas não retornem true para o mesmo item.
mixin ControleRepositoryInsertIfAbsentFake on ControleRepository {
  Future<void> _filaInsertIfAbsent = Future<void>.value();
  final List<Lancamento> _lancamentosInseridos = [];
  final List<Corrida> _corridasInseridas = [];
  final List<FechamentoDia> _fechamentosInseridos = [];

  Future<bool> _serializarInsertIfAbsent(
    Future<bool> Function() operacao,
  ) {
    final resultado = _filaInsertIfAbsent.then((_) => operacao());
    _filaInsertIfAbsent = resultado.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return resultado;
  }

  bool _mesmaCorrida(Corrida a, Corrida b) =>
      (a.id.isNotEmpty && a.id == b.id) ||
      (a.sessaoId.isNotEmpty && a.sessaoId == b.sessaoId) ||
      a.chaveDedupe == b.chaveDedupe;

  @override
  Future<bool> salvarLancamentoSeAusente(Lancamento l) =>
      _serializarInsertIfAbsent(() async {
        final atuais = await listarLancamentos();
        if (_lancamentosInseridos.any((e) => e.data == l.data) ||
            atuais.any((e) => e.data == l.data)) {
          return false;
        }
        await salvarLancamento(l);
        _lancamentosInseridos.add(l);
        return true;
      });

  @override
  Future<bool> restaurarCorridaSeAusente(Corrida c) =>
      _serializarInsertIfAbsent(() async {
        final atuais = await listarTodasCorridas();
        if (_corridasInseridas.any((e) => _mesmaCorrida(e, c)) ||
            atuais.any((e) => _mesmaCorrida(e, c))) {
          return false;
        }
        await restaurarCorrida(c);
        _corridasInseridas.add(c);
        return true;
      });

  @override
  Future<bool> restaurarFechamentoSeAusente(FechamentoDia f) =>
      _serializarInsertIfAbsent(() async {
        final atuais = await listarFechamentos();
        if (_fechamentosInseridos.any((e) => e.data == f.data) ||
            atuais.any((e) => e.data == f.data)) {
          return false;
        }
        await restaurarFechamento(f);
        _fechamentosInseridos.add(f);
        return true;
      });
}
