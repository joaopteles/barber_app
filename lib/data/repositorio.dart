import '../features/auth/domain/auth_repository.dart';
import '../features/lembretes/domain/lembretes.dart';
import 'models.dart';

/// Contrato da camada de dados. Hoje: [RepositorioSeed] em memória.
/// Com os projetos Firebase QA/prod criados, entra a implementação
/// Firestore atrás desta mesma interface (docs/ambientes.md).
abstract class Repositorio {
  List<Barbearia> barbearias();
  Barbearia? barbeariaPorSlug(String slug);
  List<Barbeiro> barbeiros(String barbeariaId);
  List<Servico> servicos(String barbeariaId);
  List<Agendamento> agendamentos(String barbeariaId);

  /// Avaliações da barbearia, mais recentes primeiro.
  List<Avaliacao> avaliacoes(String barbeariaId);

  /// Avaliação já dada para o agendamento, se houver.
  Avaliacao? avaliacaoDoAgendamento(String agendamentoId);

  /// Registra a avaliação do cliente para um atendimento já
  /// passado. Uma por agendamento: duplicar ou nota fora de 1..5
  /// lança [StateError]. No Firestore, aguarda a gravação e
  /// propaga erro (ex.: regras ainda não publicadas) sem deixar
  /// avaliação fantasma no cache.
  Future<Avaliacao> criarAvaliacao({
    required Agendamento agendamento,
    required int notaBarbearia,
    required int notaBarbeiro,
    String comentario = '',
  });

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
  });

  void cancelarAgendamento(String agendamentoId);

  /// Check-in/conclusão/falta (feature 17), só na área do dono:
  /// marca o status e, ao concluir, grava os serviços extras
  /// realizados. Atendimento passado sem marcação pode ser
  /// marcado depois; corrigir uma marcação também vale.
  /// Cancelado não pode ser marcado; extra exige nome e valor
  /// >= 0 (máx. 10). No Firestore aguarda a gravação e propaga
  /// erro sem deixar marcação fantasma no cache.
  Future<void> marcarAtendimento(
    String agendamentoId, {
    required StatusAgendamento status,
    List<ServicoExtra>? extras,
  });

  /// Lembretes pendentes conhecidos (feature 13): criados ao
  /// agendar (cliente + dono, 1 dia e 2 horas antes) e marcados
  /// cancelados ao cancelar/remarcar. No Firestore é o cache da
  /// sessão; a fila completa mora na coleção `lembretesPendentes`
  /// para a função de envio futura.
  List<LembretePendente> lembretesPendentes({String? agendamentoId});

  /// Salva o token FCM do usuário logado (`tokensPush/{uid}`),
  /// para o envio servidor futuro. Sem conta não há token: o
  /// lembrete de quem agenda sem conta é só o local do aparelho.
  Future<void> salvarTokenPush(TokenPush token);

  /// Token FCM salvo do usuário, se esta sessão já registrou um.
  TokenPush? tokenPushDoUsuario(String uid);

  /// Agendamentos vinculados à conta do cliente (feature 19),
  /// de qualquer barbearia, em ordem de horário.
  List<Agendamento> agendamentosDoCliente(String clienteUid) {
    final lista = <Agendamento>[
      for (final b in barbearias())
        ...agendamentos(b.id).where((a) => a.clienteUid == clienteUid),
    ]..sort((a, b) => a.inicio.compareTo(b.inicio));
    return lista;
  }

  /// Informa quem está logado (e os agendamentos guardados neste
  /// aparelho) para o repositório carregar só o que essa pessoa
  /// pode ver: os próprios agendamentos e, se dono, os da
  /// barbearia dele. No seed é no-op.
  Future<void> sincronizarUsuario(
    Usuario? usuario, {
    List<String> agendamentosLocaisIds = const [],
  }) async {}

  /// Vincula à conta agendamentos feitos sem conta neste aparelho:
  /// só os ids guardados localmente e com o mesmo WhatsApp
  /// informado. Retorna quantos foram vinculados.
  Future<int> vincularAgendamentosLocais({
    required String clienteUid,
    required String telefone,
    required List<String> agendamentosLocaisIds,
  }) async =>
      0;

  /// Vincula à conta os agendamentos sem conta com esse WhatsApp
  /// (feature 35): feitos sem conta em outro aparelho ou lançados
  /// manualmente pelo dono, que por isso não apareciam em "Meus
  /// agendamentos" nem podiam ser avaliados pelo cliente. Só
  /// agendamento ainda sem conta (`clienteUid` nulo) e com os
  /// mesmos dígitos de telefone. Retorna quantos foram vinculados.
  Future<int> vincularPorTelefone({
    required String clienteUid,
    required String telefone,
  }) async =>
      0;
  Barbeiro adicionarBarbeiro(String barbeariaId, String nome,
      {String? fotoUrl,
      int comissaoPercentual = 50,
      Map<int, List<(int, int)>>? jornada});
  Barbeiro salvarBarbeiro(Barbeiro barbeiro);
  Future<void> excluirBarbeiro(String barbeiroId);
  Future<void> excluirServico(String servicoId);
  Servico salvarServico(Servico servico);
  void atualizarBarbearia(Barbearia barbearia);

  /// Cadastro de nova barbearia (dono criando conta): cria a
  /// barbearia, o dono como primeiro barbeiro e serviços padrão.
  /// Nasce em teste grátis de [AssinaturaConfig.diasTeste] dias.
  Barbearia criarBarbearia({
    required String nomeBarbearia,
    required String nomeDono,
    String? donoUid,
  });

  /// Cancela a assinatura no app (sem fidelidade/multa): marca
  /// cancelada; acesso vale até o fim do período pago/teste e
  /// nada renova. É o único campo da assinatura que o dono muda
  /// — prorrogar/ativar é só processo confiável (webhook futuro).
  Future<void> cancelarAssinatura(String barbeariaId);

  /// Exclui os dados pessoais do cliente (LGPD): agendamentos
  /// dele são anonimizados (futuros também cancelados, liberando
  /// o horário), avaliações perdem o nome (nota fica, média não
  /// quebra), token push e perfil somem. A conta de login em si
  /// é apagada pelo AuthRepository depois disto.
  Future<void> excluirDadosCliente(String clienteUid);

  /// Exclui a barbearia inteira e os dados dela (equipe,
  /// serviços, agendamentos, ocupações, avaliações, lembretes).
  /// Perfil e conta do dono são apagados depois, pelo chamador.
  Future<void> excluirBarbearia(String barbeariaId);
}

/// Bloqueio brando (feature 27): barbearia bloqueada não recebe
/// agendamento novo. Lançamento manual de atendimento passado
/// (registro/contabilidade) continua permitido.
void validarAssinaturaParaAgendar(
  Barbearia? barbearia, {
  required DateTime inicio,
  required bool manual,
}) {
  if (barbearia == null || barbearia.assinaturaLiberada) return;
  if (manual && inicio.isBefore(DateTime.now())) return;
  throw StateError('Agendamento indisponível nesta barbearia no momento.');
}

/// Lembretes de um agendamento com os nomes resolvidos pelo
/// repositório (barbearia, serviço, barbeiro e dono).
List<LembretePendente> montarLembretes(Repositorio repo, Agendamento ag) {
  final barbearia =
      repo.barbearias().where((b) => b.id == ag.barbeariaId).primeiroOuNulo;
  final servico = repo
      .servicos(ag.barbeariaId)
      .where((s) => s.id == ag.servicoId)
      .primeiroOuNulo;
  final barbeiro = repo
      .barbeiros(ag.barbeariaId)
      .where((b) => b.id == ag.barbeiroId)
      .primeiroOuNulo;
  return lembretesDoAgendamento(
    agendamento: ag,
    nomeBarbearia: barbearia?.nome ?? 'Barbearia',
    nomeServico: servico?.nome ?? 'Serviço',
    nomeBarbeiro: barbeiro?.nome ?? '',
    donoUid: barbearia?.donoUid,
  );
}

Map<int, List<(int, int)>> jornadaPadrao() {
  // Seg a sex 9h-12h e 13h-19h; sábado 8h-16h; domingo fechado.
  return {
    for (var d = 1; d <= 5; d++) d: [(9 * 60, 12 * 60), (13 * 60, 19 * 60)],
    6: [(8 * 60, 16 * 60)],
  };
}

String _slugificar(String nome) {
  const acentos = {
    'á': 'a',
    'à': 'a',
    'â': 'a',
    'ã': 'a',
    'é': 'e',
    'ê': 'e',
    'í': 'i',
    'ó': 'o',
    'ô': 'o',
    'õ': 'o',
    'ú': 'u',
    'ç': 'c',
  };
  var s = nome.toLowerCase();
  acentos.forEach((k, v) => s = s.replaceAll(k, v));
  s = s.replaceAll(RegExp(r'[^a-z0-9]+'), '');
  return s.isEmpty ? 'barbearia' : s;
}

/// Regras da avaliação, iguais no seed e no Firestore.
void validarAvaliacao({
  required Agendamento agendamento,
  required int notaBarbearia,
  required int notaBarbeiro,
  required Avaliacao? existente,
}) {
  if (notaBarbearia < 1 ||
      notaBarbearia > 5 ||
      notaBarbeiro < 1 ||
      notaBarbeiro > 5) {
    throw StateError('Dê uma nota de 1 a 5 para a barbearia e o barbeiro.');
  }
  if (agendamento.status == StatusAgendamento.cancelado) {
    throw StateError('Agendamento cancelado não pode ser avaliado.');
  }
  if (agendamento.status == StatusAgendamento.falta) {
    throw StateError('Quem faltou não avalia o atendimento.');
  }
  if (!agendamento.fim.isBefore(DateTime.now()) &&
      agendamento.status != StatusAgendamento.concluido) {
    throw StateError('Avalie depois do atendimento.');
  }
  if (existente != null) {
    throw StateError('Este atendimento já foi avaliado.');
  }
}

/// Regras da marcação de atendimento, iguais no seed e no Firestore.
void validarMarcacao({
  required Agendamento agendamento,
  required StatusAgendamento status,
  List<ServicoExtra>? extras,
}) {
  if (agendamento.status == StatusAgendamento.cancelado) {
    throw StateError('Agendamento cancelado não pode ser marcado.');
  }
  if (status == StatusAgendamento.cancelado) {
    throw StateError('Use cancelar para cancelar o agendamento.');
  }
  if (extras != null) {
    if (extras.length > 10) {
      throw StateError('No máximo 10 serviços extras por atendimento.');
    }
    for (final extra in extras) {
      if (extra.nome.trim().isEmpty || extra.preco < 0) {
        throw StateError('Serviço extra precisa de nome e valor válido.');
      }
    }
  }
}

class RepositorioSeed extends Repositorio {
  RepositorioSeed() {
    final hoje = DateTime.now();
    DateTime em(int dias, int hora, int minuto) => DateTime(
          hoje.year,
          hoje.month,
          hoje.day + dias,
          hora,
          minuto,
        );
    _agendamentos.addAll([
      Agendamento(
        id: 'ag1',
        barbeariaId: 'b1',
        barbeiroId: 'bar1',
        servicoId: 's1',
        clienteNome: 'Carlos M.',
        clienteTelefone: '(31) 98888-1111',
        inicio: em(0, 10, 0),
        fim: em(0, 10, 30),
      ),
      Agendamento(
        id: 'ag2',
        barbeariaId: 'b1',
        barbeiroId: 'bar1',
        servicoId: 's3',
        clienteNome: 'Você (demo)',
        clienteTelefone: '(31) 99999-9999',
        clienteUid: 'u-cliente-demo',
        inicio: em(1, 14, 0),
        fim: em(1, 14, 50),
      ),
      Agendamento(
        id: 'ag3',
        barbeariaId: 'b1',
        barbeiroId: 'bar2',
        servicoId: 's2',
        clienteNome: 'Pedro H.',
        clienteTelefone: '(31) 97777-2222',
        inicio: em(0, 11, 0),
        fim: em(0, 11, 20),
      ),
      // Atendimento passado do cliente demo, para avaliar.
      Agendamento(
        id: 'ag0',
        barbeariaId: 'b1',
        barbeiroId: 'bar1',
        servicoId: 's1',
        clienteNome: 'Você (demo)',
        clienteTelefone: '(31) 99999-9999',
        clienteUid: 'u-cliente-demo',
        inicio: em(-2, 10, 0),
        fim: em(-2, 10, 30),
      ),
      Agendamento(
        id: 'ag4',
        barbeariaId: 'b1',
        barbeiroId: 'bar2',
        servicoId: 's1',
        clienteNome: 'Lucas R.',
        clienteTelefone: '(31) 96666-3333',
        inicio: em(0, 15, 40),
        fim: em(0, 16, 10),
      ),
      // Histórico de demonstração (feature 17): concluído com
      // extra, falta e visita anterior do mesmo cliente.
      Agendamento(
        id: 'ag5',
        barbeariaId: 'b1',
        barbeiroId: 'bar1',
        servicoId: 's1',
        clienteNome: 'Carlos M.',
        clienteTelefone: '(31) 98888-1111',
        inicio: em(-7, 10, 0),
        fim: em(-7, 10, 30),
        status: StatusAgendamento.concluido,
        extras: const [ServicoExtra(nome: 'Barba', preco: 25, servicoId: 's2')],
      ),
      Agendamento(
        id: 'ag6',
        barbeariaId: 'b1',
        barbeiroId: 'bar2',
        servicoId: 's2',
        clienteNome: 'Pedro H.',
        clienteTelefone: '(31) 97777-2222',
        inicio: em(-3, 11, 0),
        fim: em(-3, 11, 20),
        status: StatusAgendamento.falta,
      ),
      Agendamento(
        id: 'ag7',
        barbeariaId: 'b1',
        barbeiroId: 'bar2',
        servicoId: 's3',
        clienteNome: 'Carlos M.',
        clienteTelefone: '(31) 98888-1111',
        inicio: em(-14, 14, 0),
        fim: em(-14, 14, 50),
        status: StatusAgendamento.concluido,
      ),
    ]);
  }

  final List<Barbearia> _barbearias = [
    const Barbearia(
      id: 'b1',
      nome: 'Dom Corte',
      slug: 'domcorte',
      bairro: 'Centro',
      cidade: 'Juatuba',
      endereco: 'Rua das Palmeiras, 123 · Centro, Juatuba',
      descricao: 'Barbearia clássica com navalha quente, cerveja gelada e '
          'horário garantido. Chegue 5 min antes e relaxe.',
      capaUrl: 'https://images.unsplash.com/photo-1585747860715-2ba37e788b70'
          '?auto=format&fit=crop&w=1400&q=80',
      fotoUrl: 'https://images.unsplash.com/photo-1503951914875-452162b0f3f1'
          '?auto=format&fit=crop&w=400&q=80',
      // Coordenadas de exemplo (Centro de Juatuba) para a lista
      // por proximidade funcionar no demo.
      latitude: -19.9517,
      longitude: -44.3356,
    ),
    const Barbearia(
      id: 'b2',
      nome: 'Studio Ouro',
      slug: 'studioouro',
      bairro: 'Satélite',
      cidade: 'Juatuba',
      endereco: 'Av. Satélite, 456 · Satélite, Juatuba',
      descricao: 'Cortes modernos, degradê e barba desenhada.',
      capaUrl: 'https://images.unsplash.com/photo-1621605815971-fbc98d665033'
          '?auto=format&fit=crop&w=1400&q=80',
      fotoUrl: 'https://images.unsplash.com/photo-1599351431202-1e0f0137899a'
          '?auto=format&fit=crop&w=400&q=80',
      latitude: -19.9410,
      longitude: -44.3220,
    ),
    const Barbearia(
      id: 'b3',
      nome: 'Barbearia Central',
      slug: 'barbeariacentral',
      bairro: 'Centro',
      cidade: 'Mateus Leme',
      endereco: 'Rua Principal, 789 · Centro, Mateus Leme',
      descricao: 'Corte, barba e sobrancelha com hora marcada.',
      capaUrl: 'https://images.unsplash.com/photo-1521490878406-4a04d5a48c27'
          '?auto=format&fit=crop&w=1400&q=80',
      latitude: -19.9830,
      longitude: -44.4240,
    ),
    // Sem coordenadas de propósito: na lista por proximidade ela
    // aparece depois das com distância, sem quebrar.
    const Barbearia(
      id: 'b4',
      nome: 'Corte Fino',
      slug: 'cortefino',
      bairro: 'Centro',
      cidade: 'Divinópolis',
      endereco: 'Av. Central, 321 · Centro, Divinópolis',
      descricao: 'Atendimento com hora marcada.',
    ),
  ];

  final List<Barbeiro> _barbeiros = [
    Barbeiro(
      id: 'bar1',
      barbeariaId: 'b1',
      nome: 'Dom Ferreira',
      papel: Papel.dono,
      especialidade: 'Navalha e clássicos',
      fotoUrl: 'https://images.unsplash.com/photo-1506794778202-cad84cf45f1d'
          '?auto=format&fit=crop&w=400&q=80',
      jornada: jornadaPadrao(),
    ),
    Barbeiro(
      id: 'bar2',
      barbeariaId: 'b1',
      nome: 'Rafael Souza',
      especialidade: 'Degradê e freestyle',
      fotoUrl: 'https://images.unsplash.com/photo-1500648767791-00dcc994a43e'
          '?auto=format&fit=crop&w=400&q=80',
      jornada: jornadaPadrao(),
    ),
    Barbeiro(
      id: 'bar3',
      barbeariaId: 'b1',
      nome: 'Thiago Lima',
      especialidade: 'Barba e pigmentação',
      fotoUrl: 'https://images.unsplash.com/photo-1472099645785-5658abf4ff4e'
          '?auto=format&fit=crop&w=400&q=80',
      jornada: jornadaPadrao(),
    ),
    Barbeiro(
      id: 'bar4',
      barbeariaId: 'b2',
      nome: 'Marina Alves',
      papel: Papel.dono,
      especialidade: 'Cortes modernos',
      fotoUrl: 'https://images.unsplash.com/photo-1494790108377-be9c29b29330'
          '?auto=format&fit=crop&w=400&q=80',
      jornada: jornadaPadrao(),
    ),
    Barbeiro(
      id: 'bar5',
      barbeariaId: 'b3',
      nome: 'Carlos Central',
      papel: Papel.dono,
      especialidade: 'Corte e barba',
      jornada: jornadaPadrao(),
    ),
    Barbeiro(
      id: 'bar6',
      barbeariaId: 'b4',
      nome: 'Felipe Fino',
      papel: Papel.dono,
      especialidade: 'Degradê',
      jornada: jornadaPadrao(),
    ),
  ];

  final List<Servico> _servicos = [
    const Servico(
      id: 's1',
      barbeariaId: 'b1',
      nome: 'Corte',
      duracaoMinutos: 30,
      preco: 35,
      descricao: 'Tesoura ou máquina, finalização com pomada.',
    ),
    const Servico(
      id: 's2',
      barbeariaId: 'b1',
      nome: 'Barba',
      duracaoMinutos: 20,
      preco: 25,
      descricao: 'Toalha quente e navalha.',
    ),
    const Servico(
      id: 's3',
      barbeariaId: 'b1',
      nome: 'Corte + Barba',
      duracaoMinutos: 50,
      preco: 55,
      descricao: 'O combo completo da casa.',
    ),
    const Servico(
      id: 's4',
      barbeariaId: 'b2',
      nome: 'Corte',
      duracaoMinutos: 30,
      preco: 40,
    ),
    const Servico(
      id: 's5',
      barbeariaId: 'b2',
      nome: 'Corte + Barba',
      duracaoMinutos: 50,
      preco: 65,
    ),
    const Servico(
      id: 's6',
      barbeariaId: 'b3',
      nome: 'Corte',
      duracaoMinutos: 30,
      preco: 30,
    ),
    const Servico(
      id: 's7',
      barbeariaId: 'b4',
      nome: 'Corte',
      duracaoMinutos: 30,
      preco: 35,
    ),
  ];

  // Avaliações de demonstração: médias exibidas saem daqui,
  // nada de nota inventada solta no cadastro.
  final List<Avaliacao> _avaliacoes = () {
    final hoje = DateTime.now();
    DateTime em(int dias) =>
        DateTime(hoje.year, hoje.month, hoje.day + dias, 12);
    Avaliacao av(
      String id,
      String barbeariaId,
      String barbeiroId,
      String cliente,
      int notaBarbearia,
      int notaBarbeiro,
      String comentario,
      int diasAtras,
    ) =>
        Avaliacao(
          id: id,
          barbeariaId: barbeariaId,
          barbeiroId: barbeiroId,
          agendamentoId: 'demo-$id',
          clienteNome: cliente,
          notaBarbearia: notaBarbearia,
          notaBarbeiro: notaBarbeiro,
          comentario: comentario,
          criadoEm: em(-diasAtras),
        );
    return [
      av('av1', 'b1', 'bar1', 'Carlos M.', 5, 5,
          'Navalha quente impecável, horário certinho.', 3),
      av('av2', 'b1', 'bar1', 'André P.', 5, 5, '', 6),
      av('av3', 'b1', 'bar2', 'Pedro H.', 4, 5,
          'Degradê perfeito, só atrasou um pouco.', 4),
      av('av4', 'b1', 'bar2', 'Lucas R.', 5, 4, 'Ambiente top.', 9),
      av('av5', 'b1', 'bar3', 'Felipe S.', 5, 5, 'Melhor barba da região.', 5),
      av('av6', 'b1', 'bar3', 'Rafael T.', 4, 4, '', 12),
      av('av7', 'b2', 'bar4', 'Bruno A.', 5, 5, 'Corte moderno, recomendo.', 2),
      av('av8', 'b2', 'bar4', 'Diego M.', 4, 5, '', 7),
      av('av9', 'b3', 'bar5', 'João P.', 5, 5, 'Hora certinha.', 1),
    ];
  }();

  final List<Agendamento> _agendamentos = [];
  final List<LembretePendente> _lembretes = [];
  final Map<String, TokenPush> _tokensPush = {};
  int _seq = 100;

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
    String? clienteUid,
    bool manual = false,
  }) {
    validarAssinaturaParaAgendar(
      _barbearias.where((b) => b.id == barbeariaId).primeiroOuNulo,
      inicio: inicio,
      manual: manual,
    );
    final ag = Agendamento(
      id: 'ag${_seq++}',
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
    _agendamentos.add(ag);
    _lembretes.addAll(montarLembretes(this, ag));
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
    _avaliacoes.add(avaliacao);
    return avaliacao;
  }

  @override
  void cancelarAgendamento(String agendamentoId) {
    final i = _agendamentos.indexWhere((a) => a.id == agendamentoId);
    if (i >= 0) {
      _agendamentos[i] =
          _agendamentos[i].copyWith(status: StatusAgendamento.cancelado);
    }
    for (var j = 0; j < _lembretes.length; j++) {
      if (_lembretes[j].agendamentoId == agendamentoId &&
          _lembretes[j].status == StatusLembrete.pendente) {
        _lembretes[j] =
            _lembretes[j].copyWith(status: StatusLembrete.cancelado);
      }
    }
  }

  @override
  Future<void> marcarAtendimento(
    String agendamentoId, {
    required StatusAgendamento status,
    List<ServicoExtra>? extras,
  }) async {
    final i = _agendamentos.indexWhere((a) => a.id == agendamentoId);
    if (i < 0) throw StateError('Agendamento não encontrado.');
    validarMarcacao(
      agendamento: _agendamentos[i],
      status: status,
      extras: extras,
    );
    _agendamentos[i] = _agendamentos[i].copyWith(
      status: status,
      extras: extras,
    );
  }

  @override
  List<LembretePendente> lembretesPendentes(
          {String? agendamentoId}) =>
      _lembretes
          .where(
              (l) => agendamentoId == null || l.agendamentoId == agendamentoId)
          .toList()
        ..sort((a, b) => a.enviarEm.compareTo(b.enviarEm));

  @override
  Future<void> salvarTokenPush(TokenPush token) async {
    _tokensPush[token.uid] = token;
  }

  @override
  TokenPush? tokenPushDoUsuario(String uid) => _tokensPush[uid];

  @override
  Future<int> vincularAgendamentosLocais({
    required String clienteUid,
    required String telefone,
    required List<String> agendamentosLocaisIds,
  }) async {
    final digitos = telefone.replaceAll(RegExp(r'\D'), '');
    if (digitos.isEmpty) return 0;
    var vinculados = 0;
    for (var i = 0; i < _agendamentos.length; i++) {
      final a = _agendamentos[i];
      if (a.clienteUid == null &&
          agendamentosLocaisIds.contains(a.id) &&
          a.clienteTelefone.replaceAll(RegExp(r'\D'), '') == digitos) {
        _agendamentos[i] = a.copyWith(clienteUid: clienteUid);
        vinculados++;
      }
    }
    return vinculados;
  }

  @override
  Future<int> vincularPorTelefone({
    required String clienteUid,
    required String telefone,
  }) async {
    final digitos = digitosTelefone(telefone);
    if (digitos.length < 10) return 0;
    var vinculados = 0;
    for (var i = 0; i < _agendamentos.length; i++) {
      final a = _agendamentos[i];
      if (a.clienteUid == null && a.clienteTelefoneDigitos == digitos) {
        _agendamentos[i] = a.copyWith(clienteUid: clienteUid);
        vinculados++;
      }
    }
    return vinculados;
  }

  @override
  Barbeiro adicionarBarbeiro(String barbeariaId, String nome,
      {String? fotoUrl,
      int comissaoPercentual = 50,
      Map<int, List<(int, int)>>? jornada}) {
    final b = Barbeiro(
      comissaoPercentual: comissaoPercentual.clamp(0, 100),
      id: 'bar${_seq++}',
      barbeariaId: barbeariaId,
      nome: nome,
      fotoUrl: fotoUrl,
      jornada: jornada ?? jornadaPadrao(),
    );
    _barbeiros.add(b);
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
    return barbeiro;
  }

  @override
  Future<void> excluirBarbeiro(String barbeiroId) async =>
      _barbeiros.removeWhere((b) => b.id == barbeiroId);

  @override
  Future<void> excluirServico(String servicoId) async =>
      _servicos.removeWhere((s) => s.id == servicoId);

  @override
  Servico salvarServico(Servico servico) {
    final i = _servicos.indexWhere((s) => s.id == servico.id);
    if (i >= 0) {
      _servicos[i] = servico;
    } else {
      _servicos.add(servico);
    }
    return servico;
  }

  @override
  void atualizarBarbearia(Barbearia barbearia) {
    final i = _barbearias.indexWhere((b) => b.id == barbearia.id);
    if (i >= 0) _barbearias[i] = barbearia;
  }

  @override
  Barbearia criarBarbearia({
    required String nomeBarbearia,
    required String nomeDono,
    String? donoUid,
  }) {
    final id = 'b${_seq++}';
    var slug = _slugificar(nomeBarbearia);
    if (_barbearias.any((b) => b.slug == slug)) slug = '$slug${_seq++}';
    final barbearia = Barbearia(
      id: id,
      nome: nomeBarbearia.trim(),
      slug: slug,
      bairro: 'Centro',
      cidade: 'Sua cidade',
      endereco: 'Endereço a configurar na gestão',
      descricao: 'Barbearia recém-criada no Rente.',
      capaUrl: 'https://images.unsplash.com/photo-1585747860715-2ba37e788b70'
          '?auto=format&fit=crop&w=1400&q=80',
      assinaturaAte:
          DateTime.now().add(const Duration(days: AssinaturaConfig.diasTeste)),
      donoUid: donoUid,
    );
    _barbearias.add(barbearia);
    _barbeiros.add(Barbeiro(
      id: 'bar${_seq++}',
      barbeariaId: id,
      nome: nomeDono.trim(),
      papel: Papel.dono,
      jornada: jornadaPadrao(),
    ));
    _servicos.addAll([
      Servico(
          id: 's${_seq++}',
          barbeariaId: id,
          nome: 'Corte',
          duracaoMinutos: 30,
          preco: 35),
      Servico(
          id: 's${_seq++}',
          barbeariaId: id,
          nome: 'Barba',
          duracaoMinutos: 20,
          preco: 25),
      Servico(
          id: 's${_seq++}',
          barbeariaId: id,
          nome: 'Corte + Barba',
          duracaoMinutos: 50,
          preco: 55),
    ]);
    return barbearia;
  }

  @override
  Future<void> cancelarAssinatura(String barbeariaId) async {
    final i = _barbearias.indexWhere((b) => b.id == barbeariaId);
    if (i >= 0) {
      _barbearias[i] = _barbearias[i].copyWith(assinaturaCancelada: true);
    }
  }

  @override
  Future<void> excluirDadosCliente(String clienteUid) async {
    final agora = DateTime.now();
    final idsDoCliente = _agendamentos
        .where((a) => a.clienteUid == clienteUid)
        .map((a) => a.id)
        .toSet();
    for (var i = 0; i < _agendamentos.length; i++) {
      final a = _agendamentos[i];
      if (a.clienteUid != clienteUid) continue;
      _agendamentos[i] = a.copyWith(
        clienteNome: 'Cliente',
        clienteTelefone: '',
        limparClienteUid: true,
        status: a.inicio.isAfter(agora) && a.ocupaHorario
            ? StatusAgendamento.cancelado
            : a.status,
      );
    }
    for (var i = 0; i < _avaliacoes.length; i++) {
      if (idsDoCliente.contains(_avaliacoes[i].agendamentoId)) {
        _avaliacoes[i] = _avaliacoes[i].copyWith(clienteNome: 'Cliente');
      }
    }
    _tokensPush.remove(clienteUid);
  }

  @override
  Future<void> excluirBarbearia(String barbeariaId) async {
    _barbearias.removeWhere((b) => b.id == barbeariaId);
    _barbeiros.removeWhere((b) => b.barbeariaId == barbeariaId);
    _servicos.removeWhere((s) => s.barbeariaId == barbeariaId);
    _agendamentos.removeWhere((a) => a.barbeariaId == barbeariaId);
    _avaliacoes.removeWhere((a) => a.barbeariaId == barbeariaId);
    _lembretes.removeWhere((l) => l.barbeariaId == barbeariaId);
  }
}
