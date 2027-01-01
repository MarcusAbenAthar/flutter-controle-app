import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';

import 'preferencias.dart';

/// v81 (Marcus 28/12): níveis de acesso.
/// 1 = motorista pagante/comum (padrão de conta nova);
/// 2 = testador ou vitalício; 3 = só o Marcus (menu de debug).
///
/// Onde mora: campo `nivel` no documento raiz `usuarios/{uid}`
/// do Firestore — documento que o app nunca escreve (só
/// subcoleções), então promover é ato do console/admin, nunca
/// do próprio app. As regras versionadas travam autopromoção:
/// usuário não cria nem altera `nivel`. Sem documento/campo,
/// sem login ou sem rede: vale o último nível lido em cache
/// para ESTE uid; nunca lido = 1. Nenhum e-mail hardcoded.
int nivelDeDados(Map<String, dynamic>? dados) {
  final bruto = dados?['nivel'];
  final n = bruto is num ? bruto.toInt() : int.tryParse('$bruto') ?? 1;
  return n.clamp(1, 3);
}

bool podeVerDebug(int nivel) => nivel >= 3;
bool ehTestadorOuMais(int nivel) => nivel >= 2;

class ServicoNivelAcesso {
  final Preferencias _prefs;
  ServicoNivelAcesso([Preferencias? prefs]) : _prefs = prefs ?? Preferencias();

  /// Lê o nível do uid logado; atualiza o cache. Falha de rede
  /// devolve o cache do mesmo uid (ou 1). Nunca lança.
  Future<int> nivelAtual(String uid) async {
    if (uid.isEmpty) return 1;
    try {
      if (Firebase.apps.isEmpty) return await _cache(uid);
      final doc = await FirebaseFirestore.instance
          .collection('usuarios')
          .doc(uid)
          .get()
          .timeout(const Duration(seconds: 8));
      final nivel = nivelDeDados(doc.data());
      await _prefs.salvarNivelCache(uid, nivel);
      return nivel;
    } catch (_) {
      return _cache(uid);
    }
  }

  Future<int> _cache(String uid) async =>
      (await _prefs.nivelCache(uid)) ?? 1;
}
