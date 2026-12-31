import 'package:controle/services/lugares_orcamento.dart';
import 'package:controle/services/rota.dart';
import 'package:flutter_test/flutter_test.dart';

/// Favoritos + recentes do Orçamento (31/12): aceite Henkel —
/// salvar nome+endereço, buscar "Henkel", selecionar destino
/// sem rede e a rota usar o endereço/coordenada salvos.
void main() {
  const henkel = LugarOrcamento(
    nome: 'Henkel Jundiaí',
    endereco: 'Av. Exemplo, Distrito Industrial, Jundiaí - SP',
    numero: '1000',
    lat: -23.19,
    lon: -46.89,
  );

  test('aceite Henkel: salvar, buscar pelo nome e selecionar', () {
    final favoritos = adicionarFavorito(const [], henkel);
    expect(favoritos, hasLength(1));

    // Busca sem acento e só pelo primeiro nome acha o favorito.
    for (final consulta in ['Henkel', 'henkel jundiai', 'HENKEL']) {
      final achados = buscarLugaresLocais(
        favoritos: favoritos,
        recentes: const [],
        consulta: consulta,
      );
      expect(achados, hasLength(1), reason: consulta);
      expect(achados.single.favorito, isTrue);
      expect(achados.single.lugar.nome, 'Henkel Jundiaí');
    }

    // Selecionar preenche nome + endereço e número, com a
    // coordenada salva: rota não precisa geocodificar o nome.
    final sugestao = favoritos.single.paraSugestao();
    expect(sugestao.textoSelecionado(''),
        'Henkel Jundiaí — Av. Exemplo, Distrito Industrial, Jundiaí - SP');
    expect(sugestao.numero, '1000');
    expect(sugestao.lat, -23.19);
    expect(sugestao.lon, -46.89);
    // Endereço que a rota geocodifica quando não há coordenada
    // é o salvo, com número, sem o nome na frente.
    expect(henkel.enderecoCompleto,
        'Av. Exemplo, 1000, Distrito Industrial, Jundiaí - SP');
  });

  test('favorito manual sem coordenada guarda nome e endereço', () {
    const manual = LugarOrcamento(
      nome: 'Henkel Jundiaí',
      endereco: 'Av. Exemplo, Distrito Industrial, Jundiaí - SP',
      numero: '1000',
    );
    final sugestao = manual.paraSugestao();
    expect(sugestao.lat, isNull);
    expect(sugestao.endereco, manual.endereco);
    expect(sugestao.ehEmpresa, isTrue);
  });

  test('salvar de novo o mesmo endereço atualiza, não duplica', () {
    var favoritos = adicionarFavorito(const [], henkel);
    favoritos = adicionarFavorito(
      favoritos,
      const LugarOrcamento(
        nome: 'Henkel (portaria)',
        endereco: 'Av. Exemplo, Distrito Industrial, Jundiaí - SP',
        numero: '1000',
      ),
    );
    expect(favoritos, hasLength(1));
    expect(favoritos.single.nome, 'Henkel (portaria)');
  });

  test('recentes: último usado no topo, sem duplicar, com teto', () {
    var recentes = <LugarOrcamento>[];
    recentes = registrarRecente(
        recentes, const LugarOrcamento(endereco: 'Rua A, Campinas - SP'));
    recentes = registrarRecente(recentes, henkel);
    recentes = registrarRecente(
        recentes, const LugarOrcamento(endereco: 'Rua B, Campinas - SP'));
    // Reusar a Henkel move pro topo sem duplicar.
    recentes = registrarRecente(recentes, henkel);
    expect(recentes.map((r) => r.titulo),
        ['Henkel Jundiaí', 'Rua B, Campinas - SP', 'Rua A, Campinas - SP']);

    for (var i = 0; i < 15; i++) {
      recentes = registrarRecente(
          recentes, LugarOrcamento(endereco: 'Rua $i, Campinas - SP'));
    }
    expect(recentes, hasLength(10));
    expect(recentes.first.endereco, 'Rua 14, Campinas - SP');
  });

  test('busca local: favorito antes do recente, sem repetir lugar', () {
    final achados = buscarLugaresLocais(
      favoritos: const [henkel],
      recentes: const [
        henkel,
        LugarOrcamento(endereco: 'Rua Henkel, Campinas - SP'),
      ],
      consulta: 'henkel',
    );
    expect(achados, hasLength(2));
    expect(achados.first.favorito, isTrue);
    expect(achados.last.favorito, isFalse);
  });

  test('recente nasce da sugestão selecionada, com número digitado', () {
    const sugestao = SugestaoEndereco(
      titulo: 'Henkel',
      subtitulo: 'Av. Exemplo, Jundiaí - SP',
      endereco: 'Av. Exemplo, Jundiaí - SP',
      ehEmpresa: true,
      lat: -23.19,
      lon: -46.89,
    );
    final lugar =
        LugarOrcamento.deSugestao(sugestao, numeroDigitado: '1000');
    expect(lugar.nome, 'Henkel');
    expect(lugar.numero, '1000');
    expect(lugar.lat, -23.19);
  });

  test('persistência: ida e volta JSON e leitura tolerante', () {
    final json = codificarLugares(const [henkel], const [
      LugarOrcamento(endereco: 'Rua A, Campinas - SP', numero: '10'),
    ]);
    final lido = decodificarLugares(json);
    expect(lido.favoritos.single.nome, 'Henkel Jundiaí');
    expect(lido.favoritos.single.lat, -23.19);
    expect(lido.recentes.single.numero, '10');
    expect(decodificarLugares('quebrado').favoritos, isEmpty);
    expect(decodificarLugares(null).recentes, isEmpty);
  });

  test('isolamento por motorista: chave por uid dono dos dados', () async {
    final memoria = <String, String>{};
    LugaresOrcamentoStore storeDe(String? uid) => LugaresOrcamentoStore(
          ler: (chave) async => memoria[chave],
          gravar: (chave, valor) async => memoria[chave] = valor,
          uidAtual: () async => uid,
        );

    await storeDe('motorista-a').salvar(const [henkel], const []);
    expect((await storeDe('motorista-a').carregar()).favoritos, hasLength(1));
    // Outro motorista no mesmo aparelho não herda o favorito.
    expect((await storeDe('motorista-b').carregar()).favoritos, isEmpty);
    expect((await storeDe(null).carregar()).favoritos, isEmpty);
    expect(chaveLugaresParaUid('motorista-a'),
        isNot(chaveLugaresParaUid('motorista-b')));
  });
}
