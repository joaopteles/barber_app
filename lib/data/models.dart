/// Modelos de domínio. No Firestore, tudo carrega `barbeariaId`
/// (multi-tenant); ver docs/modelo-de-dados.md.

extension PrimeiroOuNulo<T> on Iterable<T> {
  T? get primeiroOuNulo => isEmpty ? null : first;
}

enum Papel { dono, barbeiro, cliente }

enum StatusAgendamento { confirmado, cancelado, concluido, falta }

enum StatusAssinatura { teste, ativa, inadimplente }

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
    this.donoUid,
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

  /// UID do dono que criou a barbearia (regras do Firestore usam
  /// para impedir vincular o perfil à barbearia de outra pessoa).
  /// Nulo nas barbearias demo/legadas.
  final String? donoUid;

  bool get assinaturaLiberada =>
      statusAssinatura != StatusAssinatura.inadimplente;

  /// URL real e compartilhável da página da barbearia no ambiente
  /// atual (produção, QA ou local). Fora da web, cai para produção.
  String get linkPublico =>
      montarLinkPublico(slug.isEmpty ? id : slug, base: Uri.base);

  Barbearia copyWith({
    int? antecedenciaCancelamentoHoras,
    StatusAssinatura? statusAssinatura,
  }) {
    return Barbearia(
      id: id,
      nome: nome,
      bairro: bairro,
      cidade: cidade,
      slug: slug,
      endereco: endereco,
      descricao: descricao,
      nota: nota,
      avaliacoes: avaliacoes,
      fotoUrl: fotoUrl,
      capaUrl: capaUrl,
      antecedenciaCancelamentoHoras:
          antecedenciaCancelamentoHoras ?? this.antecedenciaCancelamentoHoras,
      statusAssinatura: statusAssinatura ?? this.statusAssinatura,
      donoUid: donoUid,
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

  Barbeiro copyWith({String? nome, String? fotoUrl, bool limparFoto = false}) {
    return Barbeiro(
      id: id,
      barbeariaId: barbeariaId,
      nome: nome ?? this.nome,
      papel: papel,
      comissaoPercentual: comissaoPercentual,
      jornada: jornada,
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
  });

  final String id;
  final String barbeariaId;
  final String nome;
  final int duracaoMinutos;
  final double preco;
  final String descricao;

  Servico copyWith({String? nome, int? duracaoMinutos, double? preco}) {
    return Servico(
      id: id,
      barbeariaId: barbeariaId,
      nome: nome ?? this.nome,
      duracaoMinutos: duracaoMinutos ?? this.duracaoMinutos,
      preco: preco ?? this.preco,
      descricao: descricao,
    );
  }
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
  });

  final String id;
  final String barbeariaId;
  final String barbeiroId;
  final String servicoId;
  final String clienteNome;
  final String clienteTelefone;

  /// Conta do cliente que agendou logado (feature 19). Nulo em
  /// agendamento sem conta ou manual: nome + WhatsApp continuam
  /// sendo a identificação nesses casos.
  final String? clienteUid;
  final DateTime inicio;
  final DateTime fim;
  final StatusAgendamento status;

  /// Criado pelo dono/barbeiro (telefone/presencial), não pelo cliente.
  final bool manual;

  Agendamento copyWith({StatusAgendamento? status, String? clienteUid}) {
    return Agendamento(
      id: id,
      barbeariaId: barbeariaId,
      barbeiroId: barbeiroId,
      servicoId: servicoId,
      clienteNome: clienteNome,
      clienteTelefone: clienteTelefone,
      clienteUid: clienteUid ?? this.clienteUid,
      inicio: inicio,
      fim: fim,
      status: status ?? this.status,
      manual: manual,
    );
  }
}

/// Preço da assinatura: base inclui o dono; cada barbeiro adicional soma.
double precoAssinatura({required int totalBarbeiros}) {
  const base = 39.90;
  const adicional = 14.90;
  final extras = totalBarbeiros > 1 ? totalBarbeiros - 1 : 0;
  return base + extras * adicional;
}

/// Aberto agora? Qualquer barbeiro em jornada = barbearia aberta.
bool barbeariaAberta(List<Barbeiro> equipe, {DateTime? agora}) {
  final a = agora ?? DateTime.now();
  final minutos = a.hour * 60 + a.minute;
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
