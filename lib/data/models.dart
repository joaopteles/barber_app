/// Modelos de domínio. No Firestore, tudo carrega `barbeariaId`
/// (multi-tenant); ver docs/modelo-de-dados.md.

extension PrimeiroOuNulo<T> on Iterable<T> {
  T? get primeiroOuNulo => isEmpty ? null : first;
}

enum Papel { dono, barbeiro, cliente }

/// Só os dígitos de um telefone/WhatsApp, para comparar o mesmo
/// número com máscaras diferentes ("(31) 99999-0000" x "31999990000").
/// É a chave que liga um agendamento sem conta (ou manual, criado
/// pelo dono) à conta do cliente quando ele entra e informa o
/// WhatsApp (feature 35).
String digitosTelefone(String telefone) =>
    telefone.replaceAll(RegExp(r'\D'), '');

/// Ciclo do atendimento (feature 17): confirmado → compareceu
/// (check-in) → concluído; ou falta (no-show) e cancelado.
enum StatusAgendamento { confirmado, compareceu, concluido, falta, cancelado }

/// Estado gravado da assinatura. O estado que vale na tela é o
/// efetivo, derivado das datas (ver [Barbearia.statusEfetivo]):
/// teste/ativa vencem, entram em carência e depois bloqueiam
/// (bloqueio brando, feature 27). `inadimplente` é legado.
enum StatusAssinatura {
  teste,
  ativa,
  carencia,
  bloqueada,
  cancelada,
  inadimplente
}

/// Configuração da assinatura num lugar só (features 11/26/27):
/// sem fidelidade, preço final exibido é o preço cobrado.
abstract final class AssinaturaConfig {
  /// Mensalidade com 1 barbeiro (inclui o dono), preço final.
  static const double precoBase = 39.90;

  /// Cada barbeiro adicional soma isto por mês.
  static const double precoBarbeiroAdicional = 14.90;

  /// Teste grátis ao criar a barbearia, sem pedir cartão.
  static const int diasTeste = 3;

  /// Dias de carência após vencer, com aviso, antes do bloqueio
  /// brando (sem agendamento novo; agenda em modo leitura).
  static const int diasCarencia = 5;
}

/// Exceção de funcionamento num dia específico (feature 22):
/// fechado (feriado/folga/reforma), horário especial naquele
/// dia, ou aberto no horário normal (decisão registrada, ex.:
/// feriado em que o dono escolheu abrir).
enum TipoExcecaoHorario { fechado, especial, aberto }

/// Chave de data `aaaa-mm-dd` das exceções de horário.
String chaveData(DateTime dia) => '${dia.year.toString().padLeft(4, '0')}-'
    '${dia.month.toString().padLeft(2, '0')}-'
    '${dia.day.toString().padLeft(2, '0')}';

class ExcecaoHorario {
  const ExcecaoHorario({
    required this.tipo,
    this.intervalos = const [],
    this.motivo = '',
  });

  final TipoExcecaoHorario tipo;

  /// Intervalos [início, fim] em minutos desde a meia-noite;
  /// só usados quando [tipo] é especial.
  final List<(int, int)> intervalos;

  /// Ex.: nome do feriado, "Folga", "Reforma".
  final String motivo;
}

/// Funcionamento padrão da barbearia (feature 22): seg a sex
/// 9h–12h e 13h–19h, sábado 8h–16h, domingo
/// fechado. Igual à jornada padrão dos barbeiros, então
/// barbearia antiga sem o campo não muda de comportamento.
const Map<int, List<(int, int)>> funcionamentoPadrao = {
  1: [(9 * 60, 12 * 60), (13 * 60, 19 * 60)],
  2: [(9 * 60, 12 * 60), (13 * 60, 19 * 60)],
  3: [(9 * 60, 12 * 60), (13 * 60, 19 * 60)],
  4: [(9 * 60, 12 * 60), (13 * 60, 19 * 60)],
  5: [(9 * 60, 12 * 60), (13 * 60, 19 * 60)],
  6: [(8 * 60, 16 * 60)],
};

/// URL pública de produção (GitHub Pages), usada como fallback
/// fora da web. Quando houver domínio próprio, trocar aqui.
const String urlProducao = 'https://joaopteles.github.io/barber_app/';

/// Monta o link compartilhável da barbearia a partir da [base]
/// atual do app (na web, `Uri.base`), preservando o caminho de
/// publicação (ex.: `/barber_app/` no GitHub Pages) e usando a
/// rota hash `#/b/<slug>`. Sem base http(s) válida, usa produção.
String montarLinkPublico(String slug, {Uri? base}) {
  final b = base ?? Uri.base;
  if ((b.scheme == 'http' || b.scheme == 'https') && b.host.isNotEmpty) {
    final caminho = b.path.endsWith('/') ? b.path : '${b.path}/';
    return '${b.scheme}://${b.authority}$caminho#/b/$slug';
  }
  return '$urlProducao#/b/$slug';
}

class Barbearia {
  const Barbearia({
    required this.id,
    required this.nome,
    required this.bairro,
    required this.cidade,
    this.slug = '',
    this.endereco = '',
    this.descricao = '',
    this.nota = 0,
    this.avaliacoes = 0,
    this.fotoUrl,
    this.capaUrl,
    this.antecedenciaCancelamentoHoras = 2,
    this.statusAssinatura = StatusAssinatura.teste,
    this.assinaturaAte,
    this.assinaturaCancelada = false,
    this.donoUid,
    this.latitude,
    this.longitude,
    this.funcionamento = funcionamentoPadrao,
    this.excecoesHorario = const {},
  });

  final String id;
  final String nome;
  final String bairro;
  final String cidade;

  /// Identificador do link público: `<origem-do-app>/#/b/<slug>`.
  /// (Domínio próprio ainda é placeholder futuro; `navalha.app`
  /// pertence a outra empresa e não deve ser usado.)
  final String slug;
  final String endereco;
  final String descricao;

  /// Legado: nota/contagem gravadas no documento. A exibição usa
  /// as médias calculadas das avaliações reais (feature 18);
  /// estes campos não são mais fonte de nota.
  final double nota;
  final int avaliacoes;
  final String? fotoUrl;
  final String? capaUrl;

  /// Antecedência mínima (horas) para o cliente cancelar/remarcar.
  final int antecedenciaCancelamentoHoras;
  final StatusAssinatura statusAssinatura;

  /// Até quando o teste/período pago vale. Campo protegido nas
  /// regras do Firestore: só processo confiável (webhook do
  /// provedor via backend futuro) prorroga — o dono não se dá
  /// plano ativo editando o documento. Nulo em barbearia legada/
  /// demo criada antes da feature 11: tratada como liberada até
  /// o backend assumir (ver docs/monetizacao.md).
  final DateTime? assinaturaAte;

  /// Dono cancelou no app (sem fidelidade/multa): não renova e o
  /// acesso vale até [assinaturaAte]. É o único campo da
  /// assinatura que o dono pode mudar (só para true).
  final bool assinaturaCancelada;

  /// UID do dono que criou a barbearia (regras do Firestore usam
  /// para impedir vincular o perfil à barbearia de outra pessoa).
  /// Nulo nas barbearias demo/legadas.
  final String? donoUid;

  /// Coordenadas públicas da barbearia (feature 21), informadas
  /// pelo dono na gestão para a lista ordenar por proximidade.
  /// Nulas = sem localização cadastrada: aparece depois das
  /// barbearias com distância, sem quebrar a lista.
  final double? latitude;
  final double? longitude;

  /// Horários de funcionamento por dia da semana (1=segunda ...
  /// 7=domingo): intervalos [início, fim] em minutos desde a
  /// meia-noite; dia ausente/vazio = fechado. A grade do cliente
  /// é a interseção disto com a jornada do barbeiro.
  final Map<int, List<(int, int)>> funcionamento;

  /// Exceções por data (`aaaa-mm-dd`): feriado fechado, folga,
  /// horário especial ou feriado aberto por decisão do dono.
  final Map<String, ExcecaoHorario> excecoesHorario;

  /// Intervalos em que a barbearia funciona no [dia], já com a
  /// exceção da data aplicada. Vazio = fechada naquele dia.
  List<(int, int)> intervalosNoDia(DateTime dia) {
    final excecao = excecoesHorario[chaveData(dia)];
    if (excecao != null) {
      return switch (excecao.tipo) {
        TipoExcecaoHorario.fechado => const [],
        TipoExcecaoHorario.especial => excecao.intervalos,
        TipoExcecaoHorario.aberto => funcionamento[dia.weekday] ?? const [],
      };
    }
    return funcionamento[dia.weekday] ?? const [];
  }

  /// Estado efetivo agora, derivado das datas: vencida entra em
  /// carência por [AssinaturaConfig.diasCarencia] dias e depois
  /// bloqueia (brando). Cancelada vale até o fim do período e
  /// depois bloqueia sem carência de renovação.
  StatusAssinatura statusEfetivo({DateTime? agora}) {
    if (statusAssinatura == StatusAssinatura.inadimplente ||
        statusAssinatura == StatusAssinatura.bloqueada) {
      return StatusAssinatura.bloqueada;
    }
    final ate = assinaturaAte;
    if (ate == null) {
      return assinaturaCancelada
          ? StatusAssinatura.cancelada
          : statusAssinatura;
    }
    final a = agora ?? DateTime.now();
    if (!a.isAfter(ate)) {
      return assinaturaCancelada
          ? StatusAssinatura.cancelada
          : (statusAssinatura == StatusAssinatura.ativa
              ? StatusAssinatura.ativa
              : StatusAssinatura.teste);
    }
    if (assinaturaCancelada) return StatusAssinatura.bloqueada;
    final fimCarencia =
        ate.add(const Duration(days: AssinaturaConfig.diasCarencia));
    return a.isAfter(fimCarencia)
        ? StatusAssinatura.bloqueada
        : StatusAssinatura.carencia;
  }

  /// Recebe agendamento novo e gestão completa. Na carência
  /// continua liberada (com aviso); bloqueada, só leitura/exportar.
  bool assinaturaLiberadaEm({DateTime? agora}) =>
      statusEfetivo(agora: agora) != StatusAssinatura.bloqueada;

  bool get assinaturaLiberada => assinaturaLiberadaEm();

  bool get emCarencia => statusEfetivo() == StatusAssinatura.carencia;

  bool get bloqueada => statusEfetivo() == StatusAssinatura.bloqueada;

  /// URL real e compartilhável da página da barbearia no ambiente
  /// atual (produção, QA ou local). Fora da web, cai para produção.
  String get linkPublico =>
      montarLinkPublico(slug.isEmpty ? id : slug, base: Uri.base);

  Barbearia copyWith({
    String? nome,
    String? fotoUrl,
    String? capaUrl,
    bool limparFoto = false,
    String? endereco,
    String? bairro,
    String? cidade,
    double? latitude,
    double? longitude,
    bool limparCoordenadas = false,
    int? antecedenciaCancelamentoHoras,
    StatusAssinatura? statusAssinatura,
    DateTime? assinaturaAte,
    bool? assinaturaCancelada,
    Map<int, List<(int, int)>>? funcionamento,
    Map<String, ExcecaoHorario>? excecoesHorario,
  }) {
    return Barbearia(
      id: id,
      nome: nome ?? this.nome,
      bairro: bairro ?? this.bairro,
      cidade: cidade ?? this.cidade,
      slug: slug,
      endereco: endereco ?? this.endereco,
      descricao: descricao,
      nota: nota,
      avaliacoes: avaliacoes,
      fotoUrl: limparFoto ? null : (fotoUrl ?? this.fotoUrl),
      capaUrl: limparFoto ? null : (capaUrl ?? this.capaUrl),
      antecedenciaCancelamentoHoras:
          antecedenciaCancelamentoHoras ?? this.antecedenciaCancelamentoHoras,
      statusAssinatura: statusAssinatura ?? this.statusAssinatura,
      assinaturaAte: assinaturaAte ?? this.assinaturaAte,
      assinaturaCancelada: assinaturaCancelada ?? this.assinaturaCancelada,
      donoUid: donoUid,
      latitude: limparCoordenadas ? null : (latitude ?? this.latitude),
      longitude: limparCoordenadas ? null : (longitude ?? this.longitude),
      funcionamento: funcionamento ?? this.funcionamento,
      excecoesHorario: excecoesHorario ?? this.excecoesHorario,
    );
  }
}

class Barbeiro {
  const Barbeiro({
    required this.id,
    required this.barbeariaId,
    required this.nome,
    this.papel = Papel.barbeiro,
    this.comissaoPercentual = 50,
    this.jornada = const {},
    this.fotoUrl,
    this.nota = 0,
    this.especialidade = '',
  });

  final String id;
  final String barbeariaId;
  final String nome;
  final Papel papel;
  final int comissaoPercentual;
  final String? fotoUrl;

  /// Legado, ver [Barbearia.nota]: média exibida vem das avaliações.
  final double nota;
  final String especialidade;

  /// Jornada por dia da semana (1=segunda ... 7=domingo):
  /// intervalos [início, fim] em minutos desde a meia-noite.
  final Map<int, List<(int, int)>> jornada;

  Barbeiro copyWith({
    String? nome,
    String? fotoUrl,
    bool limparFoto = false,
    int? comissaoPercentual,
    Map<int, List<(int, int)>>? jornada,
  }) {
    return Barbeiro(
      id: id,
      barbeariaId: barbeariaId,
      nome: nome ?? this.nome,
      papel: papel,
      comissaoPercentual: comissaoPercentual ?? this.comissaoPercentual,
      jornada: jornada ?? this.jornada,
      fotoUrl: limparFoto ? null : (fotoUrl ?? this.fotoUrl),
      nota: nota,
      especialidade: especialidade,
    );
  }
}

class Servico {
  const Servico({
    required this.id,
    required this.barbeariaId,
    required this.nome,
    required this.duracaoMinutos,
    required this.preco,
    this.descricao = '',
    this.fotoUrl,
  });

  final String id;
  final String barbeariaId;
  final String nome;
  final int duracaoMinutos;
  final double preco;
  final String descricao;

  /// Foto exemplificando o serviço (data URL do aparelho ou URL),
  /// cadastrada pelo dono no onboarding/Ajustes e mostrada ao
  /// cliente na página da barbearia e na escolha do serviço.
  final String? fotoUrl;

  Servico copyWith({
    String? nome,
    int? duracaoMinutos,
    double? preco,
    String? fotoUrl,
    bool limparFoto = false,
  }) {
    return Servico(
      id: id,
      barbeariaId: barbeariaId,
      nome: nome ?? this.nome,
      duracaoMinutos: duracaoMinutos ?? this.duracaoMinutos,
      preco: preco ?? this.preco,
      descricao: descricao,
      fotoUrl: limparFoto ? null : (fotoUrl ?? this.fotoUrl),
    );
  }
}

/// Serviço extra realizado na hora (feature 17): da lista de
/// serviços da barbearia ([servicoId] preenchido) ou avulso
/// (nome + valor digitados pelo dono). Soma no valor do
/// atendimento, na receita do dia e na comissão do barbeiro.
class ServicoExtra {
  const ServicoExtra({required this.nome, required this.preco, this.servicoId});

  final String nome;
  final double preco;
  final String? servicoId;
}

class Agendamento {
  const Agendamento({
    required this.id,
    required this.barbeariaId,
    required this.barbeiroId,
    required this.servicoId,
    required this.clienteNome,
    required this.inicio,
    required this.fim,
    this.clienteTelefone = '',
    this.clienteUid,
    this.status = StatusAgendamento.confirmado,
    this.manual = false,
    this.extras = const [],
  });

  final String id;
  final String barbeariaId;
  final String barbeiroId;
  final String servicoId;
  final String clienteNome;
  final String clienteTelefone;

  /// WhatsApp só com dígitos: gravado no Firestore como
  /// `clienteTelefoneDigitos` para o cliente encontrar e vincular
  /// à conta os agendamentos sem conta/manuais dele (feature 35).
  String get clienteTelefoneDigitos => digitosTelefone(clienteTelefone);

  /// Conta do cliente que agendou logado (feature 19). Nulo em
  /// agendamento sem conta ou manual: nome + WhatsApp continuam
  /// sendo a identificação nesses casos.
  final String? clienteUid;
  final DateTime inicio;
  final DateTime fim;
  final StatusAgendamento status;

  /// Criado pelo dono/barbeiro (telefone/presencial), não pelo cliente.
  final bool manual;

  /// Serviços extras realizados na hora (feature 17).
  final List<ServicoExtra> extras;

  double get totalExtras => extras.fold<double>(0, (soma, e) => soma + e.preco);

  /// Valor do atendimento: serviço agendado + extras.
  double valorTotal(double precoServico) => precoServico + totalExtras;

  /// Ocupa o horário na grade: confirmado e compareceu (check-in
  /// antecipado) bloqueiam; falta/cancelado liberam.
  bool get ocupaHorario =>
      status == StatusAgendamento.confirmado ||
      status == StatusAgendamento.compareceu;

  Agendamento copyWith({
    StatusAgendamento? status,
    String? clienteUid,
    bool limparClienteUid = false,
    String? clienteNome,
    String? clienteTelefone,
    List<ServicoExtra>? extras,
  }) {
    return Agendamento(
      id: id,
      barbeariaId: barbeariaId,
      barbeiroId: barbeiroId,
      servicoId: servicoId,
      clienteNome: clienteNome ?? this.clienteNome,
      clienteTelefone: clienteTelefone ?? this.clienteTelefone,
      clienteUid: limparClienteUid ? null : (clienteUid ?? this.clienteUid),
      inicio: inicio,
      fim: fim,
      status: status ?? this.status,
      manual: manual,
      extras: extras ?? this.extras,
    );
  }
}

/// Preço mensal final da assinatura: base inclui 1 barbeiro;
/// cada adicional soma [AssinaturaConfig.precoBarbeiroAdicional].
double precoAssinatura({required int totalBarbeiros}) {
  final extras = totalBarbeiros > 1 ? totalBarbeiros - 1 : 0;
  return AssinaturaConfig.precoBase +
      extras * AssinaturaConfig.precoBarbeiroAdicional;
}

/// Aberto agora? Barbearia dentro do funcionamento do dia
/// (feature 22, com exceção da data) e algum barbeiro em jornada.
bool barbeariaAberta(
  List<Barbeiro> equipe, {
  DateTime? agora,
  Barbearia? barbearia,
}) {
  final a = agora ?? DateTime.now();
  final minutos = a.hour * 60 + a.minute;
  if (barbearia != null &&
      !barbearia
          .intervalosNoDia(a)
          .any((i) => minutos >= i.$1 && minutos < i.$2)) {
    return false;
  }
  return equipe.any((b) => (b.jornada[a.weekday] ?? const [])
      .any((i) => minutos >= i.$1 && minutos < i.$2));
}

/// Avaliação do cliente após o atendimento (feature 18): nota da
/// barbearia e do barbeiro que atendeu, 1 a 5 estrelas, comentário
/// opcional. Uma por agendamento (id do documento = agendamentoId
/// no Firestore, o que as regras usam para barrar duplicata).
class Avaliacao {
  const Avaliacao({
    required this.id,
    required this.barbeariaId,
    required this.barbeiroId,
    required this.agendamentoId,
    required this.clienteNome,
    required this.notaBarbearia,
    required this.notaBarbeiro,
    required this.criadoEm,
    this.comentario = '',
  });

  final String id;
  final String barbeariaId;
  final String barbeiroId;
  final String agendamentoId;
  final String clienteNome;

  /// 1 a 5.
  final int notaBarbearia;

  /// 1 a 5.
  final int notaBarbeiro;
  final String comentario;
  final DateTime criadoEm;

  Avaliacao copyWith({String? clienteNome}) => Avaliacao(
        id: id,
        barbeariaId: barbeariaId,
        barbeiroId: barbeiroId,
        agendamentoId: agendamentoId,
        clienteNome: clienteNome ?? this.clienteNome,
        notaBarbearia: notaBarbearia,
        notaBarbeiro: notaBarbeiro,
        comentario: comentario,
        criadoEm: criadoEm,
      );
}

/// Média e quantidade de um conjunto de notas. Sem notas,
/// [quantidade] é 0 e a UI não mostra nota inventada.
class ResumoAvaliacoes {
  const ResumoAvaliacoes({required this.media, required this.quantidade});

  final double media;
  final int quantidade;

  bool get temAvaliacoes => quantidade > 0;
}

ResumoAvaliacoes _resumo(Iterable<int> notas) {
  final lista = notas.toList();
  if (lista.isEmpty) return const ResumoAvaliacoes(media: 0, quantidade: 0);
  return ResumoAvaliacoes(
    media: lista.fold<int>(0, (soma, n) => soma + n) / lista.length,
    quantidade: lista.length,
  );
}

/// Média da barbearia a partir das avaliações dela.
ResumoAvaliacoes resumoBarbearia(List<Avaliacao> avaliacoes) =>
    _resumo(avaliacoes.map((a) => a.notaBarbearia));

/// Média de um barbeiro a partir das avaliações da barbearia.
ResumoAvaliacoes resumoBarbeiro(
        List<Avaliacao> avaliacoes, String barbeiroId) =>
    _resumo(avaliacoes
        .where((a) => a.barbeiroId == barbeiroId)
        .map((a) => a.notaBarbeiro));
