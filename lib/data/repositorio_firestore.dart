import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../features/auth/domain/auth_repository.dart';
import '../features/horarios/domain/intervalos.dart';
import '../features/lembretes/domain/lembretes.dart';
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
      // Assinatura (features 11/26/27): campos protegidos nas
      // regras — dono só cancela; prorrogar é do backend futuro.
      'assinaturaAte':
          b.assinaturaAte == null ? null : Timestamp.fromDate(b.assinaturaAte!),
      'assinaturaCancelada': b.assinaturaCancelada,
      'donoUid': b.donoUid,
      'latitude': b.latitude,
      'longitude': b.longitude,
      // Funcionamento e exceções (feature 22): leitura pública,
      // escrita só do dono (regras de barbearias).
      'funcionamento': {
        for (final e in b.funcionamento.entries)
          '${e.key}': [
            for (final i in e.value) {'inicio': i.$1, 'fim': i.$2},
          ],
      },
      'excecoesHorario': {
        for (final e in b.excecoesHorario.entries)
          e.key: {
            'tipo': e.value.tipo.name,
            'motivo': e.value.motivo,
            'intervalos': [
              for (final i in e.value.intervalos) {'inicio': i.$1, 'fim': i.$2},
            ],
          },
      },
    };

/// Intervalos gravados, com migração do formato antigo
/// abre/pausa/volta/fecha (ver intervalosDeBruto).
List<(int, int)> _intervalosDe(Object? bruto) => intervalosDeBruto(bruto);

/// Funcionamento gravado; documento antigo sem o campo usa o
/// padrão (igual à jornada padrão, nada muda para quem já usa).
Map<int, List<(int, int)>> _funcionamentoDe(Object? bruto) {
  if (bruto is! Map) return funcionamentoPadrao;
  final resultado = <int, List<(int, int)>>{};
  bruto.forEach((dia, intervalos) {
    final numero = int.tryParse('$dia');
    if (numero != null && numero >= 1 && numero <= 7) {
      resultado[numero] = _intervalosDe(intervalos);
    }
  });
  return resultado;
}

Map<String, ExcecaoHorario> _excecoesDe(Object? bruto) {
  if (bruto is! Map) return const {};
  final resultado = <String, ExcecaoHorario>{};
  bruto.forEach((data, valor) {
    if (valor is! Map) return;
    resultado['$data'] = ExcecaoHorario(
      tipo: TipoExcecaoHorario.values.firstWhere(
        (t) => t.name == valor['tipo'],
        orElse: () => TipoExcecaoHorario.fechado,
      ),
      intervalos: _intervalosDe(valor['intervalos']),
      motivo: valor['motivo'] as String? ?? '',
    );
  });
  return resultado;
}

/// Coordenadas de exemplo das barbearias demo semeadas antes da
/// feature 21: os documentos antigos no Firestore não têm
/// latitude/longitude, e sem isto a lista por proximidade não
/// ordenaria nada em QA/produção. Barbearia real cadastrada pelo
/// dono usa só as coordenadas que ele informar na gestão.
const _coordenadasDemo = <String, (double, double)>{
  'b1': (-19.9517, -44.3356),
  'b2': (-19.9410, -44.3220),
  'b3': (-19.9830, -44.4240),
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
      assinaturaAte: (m['assinaturaAte'] as Timestamp?)?.toDate(),
      assinaturaCancelada: m['assinaturaCancelada'] as bool? ?? false,
      donoUid: m['donoUid'] as String?,
      latitude: (m['latitude'] as num?)?.toDouble() ?? _coordenadasDemo[id]?.$1,
      longitude:
          (m['longitude'] as num?)?.toDouble() ?? _coordenadasDemo[id]?.$2,
      funcionamento: _funcionamentoDe(m['funcionamento']),
      excecoesHorario: _excecoesDe(m['excecoesHorario']),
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
    final numero = int.tryParse('$dia');
    if (numero != null && numero >= 1 && numero <= 7) {
      jornada[numero] = _intervalosDe(intervalos);
    }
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
      'fotoUrl': s.fotoUrl,
    };

Servico servicoDeMap(String id, Map<String, dynamic> m) => Servico(
      id: id,
      barbeariaId: m['barbeariaId'] as String? ?? '',
      nome: m['nome'] as String? ?? '',
      duracaoMinutos: (m['duracaoMinutos'] as num?)?.toInt() ?? 30,
      preco: (m['preco'] as num?)?.toDouble() ?? 0,
      descricao: m['descricao'] as String? ?? '',
      fotoUrl: m['fotoUrl'] as String?,
    );

Map<String, dynamic> agendamentoParaMap(Agendamento a) => {
      'barbeariaId': a.barbeariaId,
      'barbeiroId': a.barbeiroId,
      'servicoId': a.servicoId,
      'clienteNome': a.clienteNome,
      'clienteTelefone': a.clienteTelefone,
      // Só dígitos (feature 35): chave para o cliente encontrar e
      // vincular à conta agendamento sem conta/manual dele.
      'clienteTelefoneDigitos': a.clienteTelefoneDigitos,
      'clienteUid': a.clienteUid,
      'inicio': Timestamp.fromDate(a.inicio),
      'fim': Timestamp.fromDate(a.fim),
      'status': a.status.name,
      'manual': a.manual,
      // Extras da feature 17: nome/valor (+ serviço de origem).
      // Nunca vão para `ocupacoes` (espelho público sem valores).
      'extras': [
        for (final e in a.extras)
          {'nome': e.nome, 'preco': e.preco, 'servicoId': e.servicoId},
      ],
    };

/// Ocupação pública do horário (feature 19): espelho do
/// agendamento SEM nome, telefone ou uid, para qualquer visitante
/// calcular horários livres sem ler agendamento de outro cliente.
/// O id do documento é o mesmo do agendamento.
Map<String, dynamic> ocupacaoParaMap(Agendamento a) => {
      'barbeariaId': a.barbeariaId,
      'barbeiroId': a.barbeiroId,
      'servicoId': a.servicoId,
      'inicio': Timestamp.fromDate(a.inicio),
      'fim': Timestamp.fromDate(a.fim),
      'status': a.status.name,
    };

/// Ocupação como agendamento "cego" (sem dados do cliente), só
/// para a regra de horários livres/conflito.
Agendamento ocupacaoDeMap(String id, Map<String, dynamic> m) => Agendamento(
      id: id,
      barbeariaId: m['barbeariaId'] as String? ?? '',
      barbeiroId: m['barbeiroId'] as String? ?? '',
      servicoId: m['servicoId'] as String? ?? '',
      clienteNome: '',
      inicio: (m['inicio'] as Timestamp).toDate(),
      fim: (m['fim'] as Timestamp).toDate(),
      status: StatusAgendamento.values.firstWhere(
        (s) => s.name == m['status'],
        orElse: () => StatusAgendamento.confirmado,
      ),
    );

Agendamento agendamentoDeMap(String id, Map<String, dynamic> m) => Agendamento(
      id: id,
      barbeariaId: m['barbeariaId'] as String? ?? '',
      barbeiroId: m['barbeiroId'] as String? ?? '',
      servicoId: m['servicoId'] as String? ?? '',
      clienteNome: m['clienteNome'] as String? ?? '',
      clienteTelefone: m['clienteTelefone'] as String? ?? '',
      clienteUid: m['clienteUid'] as String?,
      inicio: (m['inicio'] as Timestamp).toDate(),
      fim: (m['fim'] as Timestamp).toDate(),
      status: StatusAgendamento.values.firstWhere(
        (s) => s.name == m['status'],
        orElse: () => StatusAgendamento.confirmado,
      ),
      manual: m['manual'] as bool? ?? false,
      extras: [
        for (final e in (m['extras'] as List? ?? const []))
          if (e is Map)
            ServicoExtra(
              nome: e['nome'] as String? ?? '',
              preco: (e['preco'] as num?)?.toDouble() ?? 0,
              servicoId: e['servicoId'] as String?,
            ),
      ],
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

/// Lembrete pendente (feature 13): fila para a função de envio
/// futura varrer e mandar via FCM. Id determinístico
/// `<agendamentoId>_<papel>_<tipo>`.
Map<String, dynamic> lembreteParaMap(LembretePendente l) => {
      'agendamentoId': l.agendamentoId,
      'barbeariaId': l.barbeariaId,
      'barbeiroId': l.barbeiroId,
      'papelDestinatario': l.papelDestinatario.name,
      'destinatarioUid': l.destinatarioUid,
      'tipo': l.tipo.codigo,
      'enviarEm': Timestamp.fromDate(l.enviarEm),
      'inicioAgendamento': Timestamp.fromDate(l.inicioAgendamento),
      'titulo': l.titulo,
      'corpo': l.corpo,
      'status': l.status.name,
    };

LembretePendente lembreteDeMap(String id, Map<String, dynamic> m) =>
    LembretePendente(
      id: id,
      agendamentoId: m['agendamentoId'] as String? ?? '',
      barbeariaId: m['barbeariaId'] as String? ?? '',
      barbeiroId: m['barbeiroId'] as String? ?? '',
      papelDestinatario: PapelDestinatario.values.firstWhere(
        (p) => p.name == m['papelDestinatario'],
        orElse: () => PapelDestinatario.cliente,
      ),
      destinatarioUid: m['destinatarioUid'] as String?,
      tipo: TipoLembrete.deCodigo(m['tipo'] as String?),
      enviarEm: (m['enviarEm'] as Timestamp).toDate(),
      inicioAgendamento: (m['inicioAgendamento'] as Timestamp).toDate(),
      titulo: m['titulo'] as String? ?? '',
      corpo: m['corpo'] as String? ?? '',
      status: StatusLembrete.values.firstWhere(
        (s) => s.name == m['status'],
        orElse: () => StatusLembrete.pendente,
      ),
    );

/// Token FCM do usuário (`tokensPush/{uid}`, feature 13).
Map<String, dynamic> tokenPushParaMap(TokenPush t) => {
      'uid': t.uid,
      'token': t.token,
      'papel': t.papel,
      'barbeariaId': t.barbeariaId,
      'atualizadoEm': Timestamp.fromDate(t.atualizadoEm),
    };

TokenPush tokenPushDeMap(String id, Map<String, dynamic> m) => TokenPush(
      uid: m['uid'] as String? ?? id,
      token: m['token'] as String? ?? '',
      papel: m['papel'] as String? ?? Papel.cliente.name,
      barbeariaId: m['barbeariaId'] as String?,
      atualizadoEm:
          (m['atualizadoEm'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );

/// Repositório Firestore com cache em memória sincronizado por
/// listeners. A interface síncrona das telas lê do cache; escritas
/// vão para o Firestore (write-through) e o cache atualiza na hora.
///
/// Agendamentos são privados (feature 19): o cache completo só tem
/// os do cliente logado, os da barbearia do dono logado e os
/// guardados neste aparelho. Horários livres vêm da coleção
/// pública `ocupacoes` (sem nome/telefone/uid). Enquanto as regras
/// antigas (leitura pública de agendamentos) estiverem publicadas,
/// o modo legado mantém a lista completa para não liberar horário
/// ocupado; ao publicar as regras novas e recarregar, entra o modo
/// escopado. Regras em firestore.rules.
class RepositorioFirestore extends Repositorio {
  RepositorioFirestore._(this._db);

  final FirebaseFirestore _db;
  final List<Barbearia> _barbearias = [];
  final List<Barbeiro> _barbeiros = [];
  final List<Servico> _servicos = [];

  /// Agendamentos completos visíveis para esta sessão.
  final Map<String, Agendamento> _agendamentos = {};

  /// Ocupações públicas (agendamentos "cegos", sem cliente).
  final Map<String, Agendamento> _ocupacoes = {};
  final List<Avaliacao> _avaliacoes = [];

  /// Lembretes criados/cancelados nesta sessão (a fila completa
  /// mora no Firestore; o app não precisa listar a dos outros).
  final Map<String, LembretePendente> _lembretes = {};
  final Map<String, TokenPush> _tokensPush = {};
  final List<StreamSubscription<dynamic>> _assinaturas = [];
  final List<StreamSubscription<dynamic>> _assinaturasPrivadas = [];
  StreamSubscription<dynamic>? _assinaturaOcupacoes;
  bool _ocupacoesNegadas = false;

  /// Regras antigas ainda publicadas: leitura pública liberada.
  bool _legadoPublico = false;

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
    // Ocupações públicas: negadas enquanto as regras antigas
    // estiverem publicadas — nesse caso o modo legado abaixo
    // cobre os horários livres.
    try {
      final ocupacoes = await _db.collection('ocupacoes').get();
      _ocupacoes
        ..clear()
        ..addEntries(ocupacoes.docs.map(
          (d) => MapEntry(d.id, ocupacaoDeMap(d.id, d.data())),
        ));
    } catch (e) {
      _ocupacoesNegadas = true;
      ultimoErro = '$e';
    }
    // Legado: se listar todos os agendamentos ainda é permitido,
    // as regras novas não foram publicadas. Mantém a lista
    // completa (horários livres corretos) até a publicação.
    try {
      final todos = await _db.collection('agendamentos').get();
      _legadoPublico = true;
      _agendamentos
        ..clear()
        ..addEntries(todos.docs.map(
          (d) => MapEntry(d.id, agendamentoDeMap(d.id, d.data())),
        ));
    } catch (e) {
      _legadoPublico = false;
      ultimoErro = '$e';
    }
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
    ouvir('avaliacoes', _avaliacoes, avaliacaoDeMap);
    _escutarOcupacoes();
    if (_legadoPublico) {
      _assinaturas.add(
        _db.collection('agendamentos').snapshots().listen(
          (snap) {
            _agendamentos
              ..clear()
              ..addEntries(snap.docs.map(
                (d) => MapEntry(d.id, agendamentoDeMap(d.id, d.data())),
              ));
            aoMudar?.call();
          },
          onError: (Object e) {
            // Regras novas publicadas com o app aberto: sai do
            // legado e passa a depender das ocupações/escopo.
            _legadoPublico = false;
            ultimoErro = '$e';
            _escutarOcupacoes(forcar: true);
          },
        ),
      );
    }
  }

  void _escutarOcupacoes({bool forcar = false}) {
    if (_assinaturaOcupacoes != null && !forcar) return;
    _assinaturaOcupacoes?.cancel();
    _assinaturaOcupacoes = _db.collection('ocupacoes').snapshots().listen(
      (snap) {
        _ocupacoesNegadas = false;
        _ocupacoes
          ..clear()
          ..addEntries(snap.docs.map(
            (d) => MapEntry(d.id, ocupacaoDeMap(d.id, d.data())),
          ));
        aoMudar?.call();
      },
      onError: (Object e) {
        _ocupacoesNegadas = true;
        ultimoErro = '$e';
      },
    );
  }

  /// Carrega só os agendamentos que [usuario] pode ver e os
  /// guardados neste aparelho; cancela listeners da sessão
  /// anterior. Também faz backfill das ocupações dos
  /// agendamentos visíveis (antigos, criados antes da feature).
  @override
  Future<void> sincronizarUsuario(
    Usuario? usuario, {
    List<String> agendamentosLocaisIds = const [],
  }) async {
    if (_ocupacoesNegadas) _escutarOcupacoes(forcar: true);
    for (final assinatura in _assinaturasPrivadas) {
      await assinatura.cancel();
    }
    _assinaturasPrivadas.clear();
    if (_legadoPublico) return;

    // Sem o legado, o cache completo é só desta sessão.
    _agendamentos.clear();

    void ouvirConsulta(Query<Map<String, dynamic>> consulta) {
      _assinaturasPrivadas.add(
        consulta.snapshots().listen(
          (snap) {
            for (final d in snap.docs) {
              _agendamentos[d.id] = agendamentoDeMap(d.id, d.data());
            }
            _backfillDigitos(snap.docs);
            _backfillOcupacoes();
            aoMudar?.call();
          },
          onError: (Object e) {
            ultimoErro = '$e';
          },
        ),
      );
    }

    if (usuario != null) {
      ouvirConsulta(
        _db
            .collection('agendamentos')
            .where('clienteUid', isEqualTo: usuario.id),
      );
      if (usuario.ehDono) {
        ouvirConsulta(
          _db
              .collection('agendamentos')
              .where('barbeariaId', isEqualTo: usuario.barbeariaId),
        );
      }
    }
    // Agendamentos deste aparelho (sem conta ou de sessão
    // anterior): busca um a um pelo id guardado. Só entra no
    // cache se for sem conta, do usuário atual ou da barbearia
    // dele — id de outra conta não vaza neste aparelho.
    for (final id in agendamentosLocaisIds) {
      try {
        final doc = await _db.collection('agendamentos').doc(id).get();
        if (!doc.exists) continue;
        final ag = agendamentoDeMap(doc.id, doc.data() ?? {});
        final visivel = ag.clienteUid == null ||
            ag.clienteUid == usuario?.id ||
            (usuario?.ehDono == true && ag.barbeariaId == usuario?.barbeariaId);
        if (visivel) _agendamentos[ag.id] = ag;
      } catch (e) {
        ultimoErro = '$e';
      }
    }
    _backfillOcupacoes();
    aoMudar?.call();
  }

  /// Grava a ocupação pública dos agendamentos visíveis que
  /// ainda não têm uma (criados antes da feature 19). As regras
  /// conferem a ocupação contra o agendamento, então isto não
  /// cria bloqueio falso. Falha em silêncio nas regras antigas.
  void _backfillOcupacoes() {
    final faltando = _agendamentos.values
        .where((a) => !_ocupacoes.containsKey(a.id))
        .toList();
    if (faltando.isEmpty) return;
    final lote = _db.batch();
    for (final ag in faltando) {
      _ocupacoes[ag.id] = ocupacaoDeMap(ag.id, ocupacaoParaMap(ag));
      lote.set(
        _db.collection('ocupacoes').doc(ag.id),
        ocupacaoParaMap(ag),
      );
    }
    lote.commit().catchError((Object e) {
      ultimoErro = '$e';
    });
  }

  @override
  Future<int> vincularAgendamentosLocais({
    required String clienteUid,
    required String telefone,
    required List<String> agendamentosLocaisIds,
  }) async {
    final digitos = telefone.replaceAll(RegExp(r'\D'), '');
    if (digitos.isEmpty) return 0;
    var vinculados = 0;
    for (final id in agendamentosLocaisIds) {
      try {
        final ref = _db.collection('agendamentos').doc(id);
        final doc = await ref.get();
        if (!doc.exists) continue;
        final ag = agendamentoDeMap(doc.id, doc.data() ?? {});
        if (ag.clienteUid != null) continue;
        if (ag.clienteTelefone.replaceAll(RegExp(r'\D'), '') != digitos) {
          continue;
        }
        await ref.update({'clienteUid': clienteUid});
        _agendamentos[ag.id] = ag.copyWith(clienteUid: clienteUid);
        vinculados++;
      } catch (e) {
        ultimoErro = '$e';
      }
    }
    if (vinculados > 0) aoMudar?.call();
    return vinculados;
  }

  /// Vincula à conta os agendamentos sem conta com esse WhatsApp
  /// (feature 35): manual do dono ou feito sem conta em outro
  /// aparelho. As regras só deixam listar/vincular quando os
  /// dígitos batem com o `telefoneDigitos` do perfil de quem está
  /// logado — por isso o perfil precisa ser salvo antes (ver
  /// AppCubit.buscarPorWhatsApp). Agendamento antigo sem
  /// `clienteTelefoneDigitos` entra depois do backfill, quando o
  /// dono abre o painel uma vez.
  @override
  Future<int> vincularPorTelefone({
    required String clienteUid,
    required String telefone,
  }) async {
    final digitos = digitosTelefone(telefone);
    if (digitos.length < 10) return 0;
    var vinculados = 0;
    try {
      final snap = await _db
          .collection('agendamentos')
          .where('clienteTelefoneDigitos', isEqualTo: digitos)
          .get();
      for (final doc in snap.docs) {
        final ag = agendamentoDeMap(doc.id, doc.data());
        if (ag.clienteUid != null) continue;
        try {
          await doc.reference.update({'clienteUid': clienteUid});
          _agendamentos[ag.id] = ag.copyWith(clienteUid: clienteUid);
          vinculados++;
        } catch (e) {
          ultimoErro = '$e';
        }
      }
    } catch (e) {
      // Regras ainda sem a feature 35 publicadas: segue sem
      // vincular, sem quebrar o login.
      ultimoErro = '$e';
    }
    if (vinculados > 0) aoMudar?.call();
    return vinculados;
  }

  /// Grava `clienteTelefoneDigitos` nos agendamentos antigos
  /// visíveis que ainda não têm o campo (feature 35), para o
  /// cliente conseguir encontrá-los pelo WhatsApp. Quem consegue
  /// gravar é o dono da barbearia (abrir o painel uma vez basta);
  /// falha em silêncio para quem não pode.
  void _backfillDigitos(
      Iterable<QueryDocumentSnapshot<Map<String, dynamic>>> docs) {
    final faltando = docs.where((d) {
      final dados = d.data();
      final telefone = dados['clienteTelefone'] as String? ?? '';
      return dados['clienteTelefoneDigitos'] == null &&
          digitosTelefone(telefone).isNotEmpty;
    }).toList();
    if (faltando.isEmpty) return;
    final lote = _db.batch();
    for (final doc in faltando) {
      lote.update(doc.reference, {
        'clienteTelefoneDigitos':
            digitosTelefone(doc.data()['clienteTelefone'] as String? ?? ''),
      });
    }
    lote.commit().catchError((Object e) {
      ultimoErro = '$e';
    });
  }

  void _gravar(String colecao, String id, Map<String, dynamic> dados) {
    _db.collection(colecao).doc(id).set(dados).catchError((Object e) {
      ultimoErro = '$e';
    });
  }

  String _novoId(String prefixo) =>
      '$prefixo${DateTime.now().microsecondsSinceEpoch}';

  /// Id de agendamento imprevisível: quem agenda sem conta acessa
  /// o próprio agendamento pelo id guardado no aparelho, então o
  /// id funciona como chave e não pode ser adivinhável por hora.
  String _novoIdAgendamento() {
    final aleatorio = Random.secure();
    final bytes = List<int>.generate(16, (_) => aleatorio.nextInt(256));
    return 'ag${base64Url.encode(bytes).replaceAll('=', '')}';
  }

  @override
  List<Barbearia> barbearias() => List.unmodifiable(_barbearias);

  @override
  Barbearia? barbeariaPorSlug(String slug) => _barbearias
      .where((b) => b.slug == slug.toLowerCase() || b.id == slug)
      .primeiroOuNulo;

  @override
  List<Barbeiro> barbeiros(String barbeariaId) =>
      _barbeiros.where((b) => b.barbeariaId == barbeariaId).toList();

  @override
  List<Servico> servicos(String barbeariaId) =>
      _servicos.where((s) => s.barbeariaId == barbeariaId).toList();

  /// Ocupações públicas + agendamentos completos visíveis, sem
  /// duplicar: o completo (com cliente) vence a ocupação cega.
  /// Horários livres enxergam tudo; nome/telefone só de quem a
  /// sessão pode ver.
  @override
  List<Agendamento> agendamentos(String barbeariaId) {
    final porId = <String, Agendamento>{
      for (final a in _ocupacoes.values)
        if (a.barbeariaId == barbeariaId) a.id: a,
      for (final a in _agendamentos.values)
        if (a.barbeariaId == barbeariaId) a.id: a,
    };
    return porId.values.toList()..sort((a, b) => a.inicio.compareTo(b.inicio));
  }

  @override
  List<Agendamento> agendamentosDoCliente(String clienteUid) =>
      _agendamentos.values.where((a) => a.clienteUid == clienteUid).toList()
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
    String? clienteUid,
    bool manual = false,
  }) {
    validarAssinaturaParaAgendar(
      _barbearias.where((b) => b.id == barbeariaId).primeiroOuNulo,
      inicio: inicio,
      manual: manual,
    );
    final ag = Agendamento(
      id: _novoIdAgendamento(),
      barbeariaId: barbeariaId,
      barbeiroId: barbeiroId,
      servicoId: servicoId,
      clienteNome: clienteNome,
      clienteTelefone: clienteTelefone,
      clienteUid: clienteUid,
      inicio: inicio,
      fim: inicio.add(Duration(minutes: duracaoMinutos)),
      manual: manual,
    );
    _agendamentos[ag.id] = ag;
    _ocupacoes[ag.id] = ocupacaoDeMap(ag.id, ocupacaoParaMap(ag));
    // Agendamento + ocupação pública + fila de lembretes na
    // mesma escrita (as regras conferem ocupação e lembretes
    // contra o agendamento com getAfter). Nas regras antigas a
    // ocupação/lembretes são negados e o lote inteiro falha:
    // nesse caso grava só o agendamento, como antes da feature,
    // e tenta a fila em seguida (o lembrete local do aparelho
    // continua valendo de qualquer forma).
    final lembretes = montarLembretes(this, ag);
    for (final l in lembretes) {
      _lembretes[l.id] = l;
    }
    final lote = _db.batch()
      ..set(_db.collection('agendamentos').doc(ag.id), agendamentoParaMap(ag))
      ..set(_db.collection('ocupacoes').doc(ag.id), ocupacaoParaMap(ag));
    for (final l in lembretes) {
      lote.set(
        _db.collection('lembretesPendentes').doc(l.id),
        lembreteParaMap(l),
      );
    }
    lote.commit().catchError((Object e) {
      ultimoErro = '$e';
      _db
          .collection('agendamentos')
          .doc(ag.id)
          .set(agendamentoParaMap(ag))
          .then((_) => _criarLembretes(lembretes))
          .catchError((Object e) {
        ultimoErro = '$e';
      });
    });
    return ag;
  }

  void _criarLembretes(List<LembretePendente> lembretes) {
    if (lembretes.isEmpty) return;
    final lote = _db.batch();
    for (final l in lembretes) {
      lote.set(
        _db.collection('lembretesPendentes').doc(l.id),
        lembreteParaMap(l),
      );
    }
    lote.commit().catchError((Object e) {
      ultimoErro = '$e';
    });
  }

  @override
  List<LembretePendente> lembretesPendentes({String? agendamentoId}) =>
      _lembretes.values
          .where(
              (l) => agendamentoId == null || l.agendamentoId == agendamentoId)
          .toList()
        ..sort((a, b) => a.enviarEm.compareTo(b.enviarEm));

  @override
  Future<void> salvarTokenPush(TokenPush token) async {
    _tokensPush[token.uid] = token;
    try {
      await _db
          .collection('tokensPush')
          .doc(token.uid)
          .set(tokenPushParaMap(token));
    } catch (e) {
      ultimoErro = '$e';
    }
  }

  @override
  TokenPush? tokenPushDoUsuario(String uid) => _tokensPush[uid];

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
    final atual = _agendamentos[agendamentoId] ?? _ocupacoes[agendamentoId];
    if (atual == null) return;
    final cancelado = atual.copyWith(status: StatusAgendamento.cancelado);
    if (_agendamentos.containsKey(agendamentoId)) {
      _agendamentos[agendamentoId] = cancelado;
    }
    _ocupacoes[agendamentoId] =
        ocupacaoDeMap(agendamentoId, ocupacaoParaMap(cancelado));
    // Status nos dois documentos na mesma escrita; nas regras
    // antigas a ocupação é negada e cai para o update simples.
    final lote = _db.batch()
      ..update(_db.collection('agendamentos').doc(agendamentoId),
          {'status': StatusAgendamento.cancelado.name})
      ..set(_db.collection('ocupacoes').doc(agendamentoId),
          ocupacaoParaMap(cancelado));
    lote.commit().catchError((Object e) {
      ultimoErro = '$e';
      _db.collection('agendamentos').doc(agendamentoId).update(
          {'status': StatusAgendamento.cancelado.name}).catchError((Object e) {
        ultimoErro = '$e';
      });
    });
    _cancelarLembretes(agendamentoId);
  }

  @override
  Future<void> marcarAtendimento(
    String agendamentoId, {
    required StatusAgendamento status,
    List<ServicoExtra>? extras,
  }) async {
    final atual = _agendamentos[agendamentoId];
    if (atual == null) throw StateError('Agendamento não encontrado.');
    validarMarcacao(agendamento: atual, status: status, extras: extras);
    final marcado = atual.copyWith(status: status, extras: extras);
    // Status + extras no agendamento e status espelhado na
    // ocupação pública (sem extras/valores), na mesma escrita:
    // as regras conferem o espelho contra o agendamento.
    try {
      final lote = _db.batch()
        ..update(_db.collection('agendamentos').doc(agendamentoId), {
          'status': status.name,
          if (extras != null)
            'extras': [
              for (final e in extras)
                {'nome': e.nome, 'preco': e.preco, 'servicoId': e.servicoId},
            ],
        })
        ..set(_db.collection('ocupacoes').doc(agendamentoId),
            ocupacaoParaMap(marcado));
      await lote.commit();
    } catch (e) {
      ultimoErro = '$e';
      throw StateError(
        'Não foi possível marcar o atendimento. Tente de novo.',
      );
    }
    _agendamentos[agendamentoId] = marcado;
    _ocupacoes[agendamentoId] =
        ocupacaoDeMap(agendamentoId, ocupacaoParaMap(marcado));
    // Faltou/concluiu: lembrete futuro não faz mais sentido.
    if (status == StatusAgendamento.falta ||
        status == StatusAgendamento.concluido) {
      _cancelarLembretes(agendamentoId);
    }
  }

  /// Marca os lembretes do agendamento como cancelados na fila
  /// (ids determinísticos, sem precisar consultar). Documento
  /// que não existe (agendamento antigo ou regras não
  /// publicadas na criação) falha em silêncio, um a um.
  void _cancelarLembretes(String agendamentoId) {
    for (final papel in PapelDestinatario.values) {
      for (final tipo in TipoLembrete.values) {
        final id = LembretePendente.idDe(agendamentoId, papel, tipo);
        final atual = _lembretes[id];
        if (atual != null && atual.status == StatusLembrete.pendente) {
          _lembretes[id] = atual.copyWith(status: StatusLembrete.cancelado);
        }
        _db
            .collection('lembretesPendentes')
            .doc(id)
            .update({'status': StatusLembrete.cancelado.name}).catchError(
          (Object e) {
            ultimoErro = '$e';
          },
        );
      }
    }
  }

  @override
  Barbeiro adicionarBarbeiro(String barbeariaId, String nome,
      {String? fotoUrl,
      int comissaoPercentual = 50,
      Map<int, List<(int, int)>>? jornada}) {
    final b = Barbeiro(
      comissaoPercentual: comissaoPercentual.clamp(0, 100),
      id: _novoId('bar'),
      barbeariaId: barbeariaId,
      nome: nome,
      fotoUrl: fotoUrl,
      jornada: jornada ?? jornadaPadrao(),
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
    String? donoUid,
  }) {
    // Reaproveita a lógica de slug/serviços padrão do seed sobre um
    // repositório temporário e grava o resultado no Firestore.
    final temporario = RepositorioSeed();
    final criada = temporario.criarBarbearia(
      nomeBarbearia: nomeBarbearia,
      nomeDono: nomeDono,
      donoUid: donoUid,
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
      statusAssinatura: criada.statusAssinatura,
      assinaturaAte: criada.assinaturaAte,
      donoUid: donoUid,
      latitude: criada.latitude,
      longitude: criada.longitude,
      funcionamento: criada.funcionamento,
      excecoesHorario: criada.excecoesHorario,
    );
    _barbearias.add(barbearia);
    final dono = Barbeiro(
      id: _novoId('bar'),
      barbeariaId: barbearia.id,
      nome: nomeDono.trim(),
      papel: Papel.dono,
      jornada: jornadaPadrao(),
    );
    _barbeiros.add(dono);
    final servicosNovos = <Servico>[];
    for (final s in temporario.servicos(criada.id)) {
      final servico = Servico(
        id: _novoId('s'),
        barbeariaId: barbearia.id,
        nome: s.nome,
        duracaoMinutos: s.duracaoMinutos,
        preco: s.preco,
        fotoUrl: s.fotoUrl,
      );
      _servicos.add(servico);
      servicosNovos.add(servico);
    }
    // Barbearia primeiro: as regras só deixam criar barbeiro/
    // serviço de barbearia cujo donoUid é o usuário logado (ou
    // já vinculada ao perfil dele).
    _db
        .collection('barbearias')
        .doc(barbearia.id)
        .set(barbeariaParaMap(barbearia))
        .then((_) {
      _gravar('barbeiros', dono.id, barbeiroParaMap(dono));
      for (final servico in servicosNovos) {
        _gravar('servicos', servico.id, servicoParaMap(servico));
      }
    }).catchError((Object e) {
      ultimoErro = '$e';
    });
    return barbearia;
  }

  @override
  Future<void> cancelarAssinatura(String barbeariaId) async {
    // Só o campo de cancelamento: as regras barram o dono de
    // mexer em status/prazo (fraude de plano ativo).
    await _db
        .collection('barbearias')
        .doc(barbeariaId)
        .update({'assinaturaCancelada': true});
    final i = _barbearias.indexWhere((b) => b.id == barbeariaId);
    if (i >= 0) {
      _barbearias[i] = _barbearias[i].copyWith(assinaturaCancelada: true);
    }
    aoMudar?.call();
  }

  @override
  Future<void> excluirDadosCliente(String clienteUid) async {
    final agora = DateTime.now();
    final snap = await _db
        .collection('agendamentos')
        .where('clienteUid', isEqualTo: clienteUid)
        .get();
    final lote = _db.batch();
    for (final doc in snap.docs) {
      final a = agendamentoDeMap(doc.id, doc.data());
      final cancelar = a.inicio.isAfter(agora) && a.ocupaHorario;
      final anonimo = a.copyWith(
        clienteNome: 'Cliente',
        clienteTelefone: '',
        limparClienteUid: true,
        status: cancelar ? StatusAgendamento.cancelado : a.status,
      );
      lote.set(doc.reference, agendamentoParaMap(anonimo));
      if (cancelar) {
        lote.set(
          _db.collection('ocupacoes').doc(a.id),
          ocupacaoParaMap(anonimo),
        );
      }
      _agendamentos[a.id] = anonimo;
      final i = _avaliacoes.indexWhere((av) => av.agendamentoId == a.id);
      if (i >= 0) {
        _avaliacoes[i] = _avaliacoes[i].copyWith(clienteNome: 'Cliente');
      }
    }
    final lembretes = await _db
        .collection('lembretesPendentes')
        .where('destinatarioUid', isEqualTo: clienteUid)
        .get();
    for (final doc in lembretes.docs) {
      lote.delete(doc.reference);
      _lembretes.remove(doc.id);
    }
    // Avaliação perde o nome; nota/comentário ficam para a média
    // da barbearia não quebrar (regras só permitem trocar o nome
    // por 'Cliente'). Só entra no lote quem existe.
    for (final doc in snap.docs) {
      final ref = _db.collection('avaliacoes').doc(doc.id);
      if ((await ref.get()).exists) {
        lote.update(ref, {'clienteNome': 'Cliente'});
      }
    }
    lote.delete(_db.collection('tokensPush').doc(clienteUid));
    lote.delete(_db.collection('users').doc(clienteUid));
    _tokensPush.remove(clienteUid);
    await lote.commit();
    aoMudar?.call();
  }

  @override
  Future<void> excluirBarbearia(String barbeariaId) async {
    // Filhos primeiro, barbearia por último: as regras de dono
    // dependem do vínculo no perfil, não do documento dela.
    Future<void> apagarColecao(String colecao) async {
      final snap = await _db
          .collection(colecao)
          .where('barbeariaId', isEqualTo: barbeariaId)
          .get();
      var lote = _db.batch();
      var n = 0;
      for (final doc in snap.docs) {
        lote.delete(doc.reference);
        if (++n == 400) {
          await lote.commit();
          lote = _db.batch();
          n = 0;
        }
      }
      if (n > 0) await lote.commit();
    }

    for (final colecao in [
      'agendamentos',
      'ocupacoes',
      'avaliacoes',
      'lembretesPendentes',
      'barbeiros',
      'servicos',
    ]) {
      await apagarColecao(colecao);
    }
    await _db.collection('barbearias').doc(barbeariaId).delete();
    _barbearias.removeWhere((b) => b.id == barbeariaId);
    _barbeiros.removeWhere((b) => b.barbeariaId == barbeariaId);
    _servicos.removeWhere((s) => s.barbeariaId == barbeariaId);
    _agendamentos.removeWhere((_, a) => a.barbeariaId == barbeariaId);
    _ocupacoes.removeWhere((_, a) => a.barbeariaId == barbeariaId);
    _avaliacoes.removeWhere((a) => a.barbeariaId == barbeariaId);
    _lembretes.removeWhere((_, l) => l.barbeariaId == barbeariaId);
    aoMudar?.call();
  }
}
