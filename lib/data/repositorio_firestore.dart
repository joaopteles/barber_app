import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import 'models.dart';
import 'repositorio.dart';

/// Serialização Firestore (funções puras, testáveis).
Map<String, dynamic> barbeariaParaMap(Barbearia b) => {
      'nome': b.nome,
      'slug': b.slug,
      'bairro': b.bairro,
      'cidade': b.cidade,
      'endereco': b.endereco,
      'descricao': b.descricao,
      'nota': b.nota,
      'avaliacoes': b.avaliacoes,
      'fotoUrl': b.fotoUrl,
      'capaUrl': b.capaUrl,
      'antecedenciaCancelamentoHoras': b.antecedenciaCancelamentoHoras,
      'statusAssinatura': b.statusAssinatura.name,
    };

Barbearia barbeariaDeMap(String id, Map<String, dynamic> m) => Barbearia(
      id: id,
      nome: m['nome'] as String? ?? '',
      slug: m['slug'] as String? ?? '',
      bairro: m['bairro'] as String? ?? '',
      cidade: m['cidade'] as String? ?? '',
      endereco: m['endereco'] as String? ?? '',
      descricao: m['descricao'] as String? ?? '',
      nota: (m['nota'] as num?)?.toDouble() ?? 0,
      avaliacoes: (m['avaliacoes'] as num?)?.toInt() ?? 0,
      fotoUrl: m['fotoUrl'] as String?,
      capaUrl: m['capaUrl'] as String?,
      antecedenciaCancelamentoHoras:
          (m['antecedenciaCancelamentoHoras'] as num?)?.toInt() ?? 2,
      statusAssinatura: StatusAssinatura.values.firstWhere(
        (s) => s.name == m['statusAssinatura'],
        orElse: () => StatusAssinatura.teste,
      ),
    );

Map<String, dynamic> barbeiroParaMap(Barbeiro b) => {
      'barbeariaId': b.barbeariaId,
      'nome': b.nome,
      'papel': b.papel.name,
      'comissaoPercentual': b.comissaoPercentual,
      'fotoUrl': b.fotoUrl,
      'nota': b.nota,
      'especialidade': b.especialidade,
      'jornada': {
        for (final e in b.jornada.entries)
          '${e.key}': [
            for (final i in e.value) {'inicio': i.$1, 'fim': i.$2},
          ],
      },
    };

Barbeiro barbeiroDeMap(String id, Map<String, dynamic> m) {
  final jornadaBruta = (m['jornada'] as Map?) ?? {};
  final jornada = <int, List<(int, int)>>{};
  jornadaBruta.forEach((dia, intervalos) {
    final lista = <(int, int)>[];
    for (final i in (intervalos as List? ?? [])) {
      final mapa = i as Map;
      lista.add((
        (mapa['inicio'] as num).toInt(),
        (mapa['fim'] as num).toInt(),
      ));
    }
    jornada[int.parse('$dia')] = lista;
  });
  return Barbeiro(
    id: id,
    barbeariaId: m['barbeariaId'] as String? ?? '',
    nome: m['nome'] as String? ?? '',
    papel: Papel.values.firstWhere(
      (p) => p.name == m['papel'],
      orElse: () => Papel.barbeiro,
    ),
    comissaoPercentual: (m['comissaoPercentual'] as num?)?.toInt() ?? 50,
    fotoUrl: m['fotoUrl'] as String?,
    nota: (m['nota'] as num?)?.toDouble() ?? 0,
    especialidade: m['especialidade'] as String? ?? '',
    jornada: jornada,
  );
}

Map<String, dynamic> servicoParaMap(Servico s) => {
      'barbeariaId': s.barbeariaId,
      'nome': s.nome,
      'duracaoMinutos': s.duracaoMinutos,
      'preco': s.preco,
      'descricao': s.descricao,
    };

Servico servicoDeMap(String id, Map<String, dynamic> m) => Servico(
      id: id,
      barbeariaId: m['barbeariaId'] as String? ?? '',
      nome: m['nome'] as String? ?? '',
      duracaoMinutos: (m['duracaoMinutos'] as num?)?.toInt() ?? 30,
      preco: (m['preco'] as num?)?.toDouble() ?? 0,
      descricao: m['descricao'] as String? ?? '',
    );

Map<String, dynamic> agendamentoParaMap(Agendamento a) => {
      'barbeariaId': a.barbeariaId,
      'barbeiroId': a.barbeiroId,
      'servicoId': a.servicoId,
      'clienteNome': a.clienteNome,
      'clienteTelefone': a.clienteTelefone,
      'inicio': Timestamp.fromDate(a.inicio),
      'fim': Timestamp.fromDate(a.fim),
      'status': a.status.name,
      'manual': a.manual,
    };

Agendamento agendamentoDeMap(String id, Map<String, dynamic> m) => Agendamento(
      id: id,
      barbeariaId: m['barbeariaId'] as String? ?? '',
      barbeiroId: m['barbeiroId'] as String? ?? '',
      servicoId: m['servicoId'] as String? ?? '',
      clienteNome: m['clienteNome'] as String? ?? '',
      clienteTelefone: m['clienteTelefone'] as String? ?? '',
      inicio: (m['inicio'] as Timestamp).toDate(),
      fim: (m['fim'] as Timestamp).toDate(),
      status: StatusAgendamento.values.firstWhere(
        (s) => s.name == m['status'],
        orElse: () => StatusAgendamento.confirmado,
      ),
      manual: m['manual'] as bool? ?? false,
    );

Map<String, dynamic> avaliacaoParaMap(Avaliacao a) => {
      'barbeariaId': a.barbeariaId,
      'barbeiroId': a.barbeiroId,
      'agendamentoId': a.agendamentoId,
      'clienteNome': a.clienteNome,
      'notaBarbearia': a.notaBarbearia,
      'notaBarbeiro': a.notaBarbeiro,
      'comentario': a.comentario,
      'criadoEm': Timestamp.fromDate(a.criadoEm),
    };

Avaliacao avaliacaoDeMap(String id, Map<String, dynamic> m) => Avaliacao(
      id: id,
      barbeariaId: m['barbeariaId'] as String? ?? '',
      barbeiroId: m['barbeiroId'] as String? ?? '',
      agendamentoId: m['agendamentoId'] as String? ?? id,
      clienteNome: m['clienteNome'] as String? ?? '',
      notaBarbearia: (m['notaBarbearia'] as num?)?.toInt() ?? 0,
      notaBarbeiro: (m['notaBarbeiro'] as num?)?.toInt() ?? 0,
      comentario: m['comentario'] as String? ?? '',
      criadoEm: (m['criadoEm'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );

/// Repositório Firestore com cache em memória sincronizado por
/// listeners. A interface síncrona das telas lê do cache; escritas
/// vão para o Firestore (write-through) e o cache atualiza na hora.
///
/// Se as regras ainda não foram publicadas (modo produção nega
/// tudo), [carregar] lança e o main cai para o seed, com aviso na
/// UI — o fluxo demo não quebra. Regras em firestore.rules.
class RepositorioFirestore implements Repositorio {
  RepositorioFirestore._(this._db);

  final FirebaseFirestore _db;
  final List<Barbearia> _barbearias = [];
  final List<Barbeiro> _barbeiros = [];
  final List<Servico> _servicos = [];
  final List<Agendamento> _agendamentos = [];
  final List<Avaliacao> _avaliacoes = [];
  final List<StreamSubscription<dynamic>> _assinaturas = [];

  /// Chamado quando dados remotos mudam (main liga no AppCubit).
  void Function()? aoMudar;

  /// Último erro de escrita (ex.: permissão), para aviso na UI.
  String? ultimoErro;

  static Future<RepositorioFirestore> carregar({
    FirebaseFirestore? db,
  }) async {
    final repo = RepositorioFirestore._(db ?? FirebaseFirestore.instance);
    await repo._carregarInicial().timeout(const Duration(seconds: 12));
    repo._escutar();
    return repo;
  }

  Future<void> _carregarInicial() async {
    final snap = await _db.collection('barbearias').get();
    if (snap.docs.isEmpty) {
      await _semear();
    }
    final resultados = await Future.wait([
      _db.collection('barbearias').get(),
      _db.collection('barbeiros').get(),
      _db.collection('servicos').get(),
      _db.collection('agendamentos').get(),
    ]);
    _barbearias
      ..clear()
      ..addAll(resultados[0].docs.map((d) => barbeariaDeMap(d.id, d.data())));
    _barbeiros
      ..clear()
      ..addAll(resultados[1].docs.map((d) => barbeiroDeMap(d.id, d.data())));
    _servicos
      ..clear()
      ..addAll(resultados[2].docs.map((d) => servicoDeMap(d.id, d.data())));
    _agendamentos
      ..clear()
      ..addAll(resultados[3].docs.map((d) => agendamentoDeMap(d.id, d.data())));
    // Avaliações: se as regras novas ainda não foram publicadas
    // nos consoles, a coleção é negada — o app segue sem notas
    // em vez de cair inteiro para o modo demo.
    try {
      final snap = await _db.collection('avaliacoes').get();
      _avaliacoes
        ..clear()
        ..addAll(snap.docs.map((d) => avaliacaoDeMap(d.id, d.data())));
    } catch (e) {
      ultimoErro = '$e';
    }
  }

  /// Primeira vez no projeto: grava a barbearia demo (Dom Corte)
  /// para o link /b/domcorte funcionar de cara.
  Future<void> _semear() async {
    final seed = RepositorioSeed();
    final lote = _db.batch();
    for (final b in seed.barbearias()) {
      lote.set(_db.collection('barbearias').doc(b.id), barbeariaParaMap(b));
      for (final barbeiro in seed.barbeiros(b.id)) {
        lote.set(
          _db.collection('barbeiros').doc(barbeiro.id),
          barbeiroParaMap(barbeiro),
        );
      }
      for (final s in seed.servicos(b.id)) {
        lote.set(_db.collection('servicos').doc(s.id), servicoParaMap(s));
      }
    }
    for (final b in seed.barbearias()) {
      for (final a in seed.avaliacoes(b.id)) {
        lote.set(
          _db.collection('avaliacoes').doc(a.agendamentoId),
          avaliacaoParaMap(a),
        );
      }
    }
    await lote.commit();
  }

  void _escutar() {
    void ouvir<T>(
      String colecao,
      List<T> cache,
      T Function(String, Map<String, dynamic>) deMap,
    ) {
      _assinaturas.add(
        _db.collection(colecao).snapshots().listen(
          (snap) {
            cache
              ..clear()
              ..addAll(snap.docs.map((d) => deMap(d.id, d.data())));
            aoMudar?.call();
          },
          onError: (Object e) {
            ultimoErro = '$e';
          },
        ),
      );
    }

    ouvir('barbearias', _barbearias, barbeariaDeMap);
    ouvir('barbeiros', _barbeiros, barbeiroDeMap);
    ouvir('servicos', _servicos, servicoDeMap);
    ouvir('agendamentos', _agendamentos, agendamentoDeMap);
    ouvir('avaliacoes', _avaliacoes, avaliacaoDeMap);
  }

  void _gravar(String colecao, String id, Map<String, dynamic> dados) {
    _db.collection(colecao).doc(id).set(dados).catchError((Object e) {
      ultimoErro = '$e';
    });
  }

  String _novoId(String prefixo) =>
      '$prefixo${DateTime.now().microsecondsSinceEpoch}';

  @override
  List<Barbearia> barbearias() => List.unmodifiable(_barbearias);

  @override
  Barbearia? barbeariaPorSlug(String slug) =>
      _barbearias.where((b) => b.slug == slug.toLowerCase()).primeiroOuNulo;

  @override
  List<Barbeiro> barbeiros(String barbeariaId) =>
      _barbeiros.where((b) => b.barbeariaId == barbeariaId).toList();

  @override
  List<Servico> servicos(String barbeariaId) =>
      _servicos.where((s) => s.barbeariaId == barbeariaId).toList();

  @override
  List<Agendamento> agendamentos(String barbeariaId) =>
      _agendamentos.where((a) => a.barbeariaId == barbeariaId).toList()
        ..sort((a, b) => a.inicio.compareTo(b.inicio));

  @override
  Agendamento criarAgendamento({
    required String barbeariaId,
    required String barbeiroId,
    required String servicoId,
    required String clienteNome,
    required DateTime inicio,
    required int duracaoMinutos,
    String clienteTelefone = '',
    bool manual = false,
  }) {
    final ag = Agendamento(
      id: _novoId('ag'),
      barbeariaId: barbeariaId,
      barbeiroId: barbeiroId,
      servicoId: servicoId,
      clienteNome: clienteNome,
      clienteTelefone: clienteTelefone,
      inicio: inicio,
      fim: inicio.add(Duration(minutes: duracaoMinutos)),
      manual: manual,
    );
    _agendamentos.add(ag);
    _gravar('agendamentos', ag.id, agendamentoParaMap(ag));
    return ag;
  }

  @override
  List<Avaliacao> avaliacoes(String barbeariaId) =>
      _avaliacoes.where((a) => a.barbeariaId == barbeariaId).toList()
        ..sort((a, b) => b.criadoEm.compareTo(a.criadoEm));

  @override
  Avaliacao? avaliacaoDoAgendamento(String agendamentoId) =>
      _avaliacoes.where((a) => a.agendamentoId == agendamentoId).primeiroOuNulo;

  @override
  Future<Avaliacao> criarAvaliacao({
    required Agendamento agendamento,
    required int notaBarbearia,
    required int notaBarbeiro,
    String comentario = '',
  }) async {
    validarAvaliacao(
      agendamento: agendamento,
      notaBarbearia: notaBarbearia,
      notaBarbeiro: notaBarbeiro,
      existente: avaliacaoDoAgendamento(agendamento.id),
    );
    // ID do documento = agendamentoId: as regras só permitem
    // criar, nunca atualizar, então duplicar é barrado no banco
    // mesmo se dois aparelhos avaliarem ao mesmo tempo.
    final avaliacao = Avaliacao(
      id: agendamento.id,
      barbeariaId: agendamento.barbeariaId,
      barbeiroId: agendamento.barbeiroId,
      agendamentoId: agendamento.id,
      clienteNome: agendamento.clienteNome,
      notaBarbearia: notaBarbearia,
      notaBarbeiro: notaBarbeiro,
      comentario: comentario.trim(),
      criadoEm: DateTime.now(),
    );
    try {
      await _db
          .collection('avaliacoes')
          .doc(avaliacao.id)
          .set(avaliacaoParaMap(avaliacao));
    } catch (e) {
      ultimoErro = '$e';
      throw StateError(
        'Não foi possível enviar a avaliação. Tente de novo.',
      );
    }
    _avaliacoes.add(avaliacao);
    return avaliacao;
  }

  @override
  void cancelarAgendamento(String agendamentoId) {
    final i = _agendamentos.indexWhere((a) => a.id == agendamentoId);
    if (i >= 0) {
      _agendamentos[i] =
          _agendamentos[i].copyWith(status: StatusAgendamento.cancelado);
      _db.collection('agendamentos').doc(agendamentoId).update(
          {'status': StatusAgendamento.cancelado.name}).catchError((Object e) {
        ultimoErro = '$e';
      });
    }
  }

  @override
  Barbeiro adicionarBarbeiro(String barbeariaId, String nome,
      {String? fotoUrl}) {
    final b = Barbeiro(
      id: _novoId('bar'),
      barbeariaId: barbeariaId,
      nome: nome,
      fotoUrl: fotoUrl,
      jornada: jornadaPadrao(),
    );
    _barbeiros.add(b);
    _gravar('barbeiros', b.id, barbeiroParaMap(b));
    return b;
  }

  @override
  Barbeiro salvarBarbeiro(Barbeiro barbeiro) {
    final i = _barbeiros.indexWhere((b) => b.id == barbeiro.id);
    if (i >= 0) {
      _barbeiros[i] = barbeiro;
    } else {
      _barbeiros.add(barbeiro);
    }
    _gravar('barbeiros', barbeiro.id, barbeiroParaMap(barbeiro));
    return barbeiro;
  }

  @override
  Future<void> excluirBarbeiro(String barbeiroId) async {
    final removido = _barbeiros.where((b) => b.id == barbeiroId).primeiroOuNulo;
    _barbeiros.removeWhere((b) => b.id == barbeiroId);
    try {
      await _db.collection('barbeiros').doc(barbeiroId).delete();
    } catch (e) {
      // Sem permissão (ex.: item de outra barbearia): restaura o
      // cache e propaga para a UI avisar, em vez de sumir e voltar.
      if (removido != null) _barbeiros.add(removido);
      ultimoErro = '$e';
      throw StateError('Não foi possível excluir o barbeiro. Só o dono da '
          'barbearia dele pode excluir.');
    }
  }

  @override
  Future<void> excluirServico(String servicoId) async {
    final removido = _servicos.where((s) => s.id == servicoId).primeiroOuNulo;
    _servicos.removeWhere((s) => s.id == servicoId);
    try {
      await _db.collection('servicos').doc(servicoId).delete();
    } catch (e) {
      if (removido != null) _servicos.add(removido);
      ultimoErro = '$e';
      throw StateError('Não foi possível excluir o serviço. Só o dono da '
          'barbearia dele pode excluir.');
    }
  }

  @override
  Servico salvarServico(Servico servico) {
    final i = _servicos.indexWhere((s) => s.id == servico.id);
    if (i >= 0) {
      _servicos[i] = servico;
    } else {
      _servicos.add(servico);
    }
    _gravar('servicos', servico.id, servicoParaMap(servico));
    return servico;
  }

  @override
  void atualizarBarbearia(Barbearia barbearia) {
    final i = _barbearias.indexWhere((b) => b.id == barbearia.id);
    if (i >= 0) _barbearias[i] = barbearia;
    _gravar('barbearias', barbearia.id, barbeariaParaMap(barbearia));
  }

  @override
  Barbearia criarBarbearia({
    required String nomeBarbearia,
    required String nomeDono,
  }) {
    // Reaproveita a lógica de slug/serviços padrão do seed sobre um
    // repositório temporário e grava o resultado no Firestore.
    final temporario = RepositorioSeed();
    final criada = temporario.criarBarbearia(
      nomeBarbearia: nomeBarbearia,
      nomeDono: nomeDono,
    );
    final barbearia = Barbearia(
      id: _novoId('b'),
      nome: criada.nome,
      slug: _barbearias.any((b) => b.slug == criada.slug)
          ? '${criada.slug}${DateTime.now().millisecondsSinceEpoch % 10000}'
          : criada.slug,
      bairro: criada.bairro,
      cidade: criada.cidade,
      endereco: criada.endereco,
      descricao: criada.descricao,
      capaUrl: criada.capaUrl,
    );
    _barbearias.add(barbearia);
    _gravar('barbearias', barbearia.id, barbeariaParaMap(barbearia));
    final dono = Barbeiro(
      id: _novoId('bar'),
      barbeariaId: barbearia.id,
      nome: nomeDono.trim(),
      papel: Papel.dono,
      jornada: jornadaPadrao(),
    );
    _barbeiros.add(dono);
    _gravar('barbeiros', dono.id, barbeiroParaMap(dono));
    for (final s in temporario.servicos(criada.id)) {
      final servico = Servico(
        id: _novoId('s'),
        barbeariaId: barbearia.id,
        nome: s.nome,
        duracaoMinutos: s.duracaoMinutos,
        preco: s.preco,
      );
      _servicos.add(servico);
      _gravar('servicos', servico.id, servicoParaMap(servico));
    }
    return barbearia;
  }
}
