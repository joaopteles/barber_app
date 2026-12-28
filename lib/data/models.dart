/// Modelos de domínio. No Firestore, tudo carrega `barbeariaId`
/// (multi-tenant); ver docs/modelo-de-dados.md.

extension PrimeiroOuNulo<T> on Iterable<T> {
  T? get primeiroOuNulo => isEmpty ? null : first;
}

enum Papel { dono, barbeiro, cliente }

enum StatusAgendamento { confirmado, cancelado, concluido, falta }

enum StatusAssinatura { teste, ativa, inadimplente }

class Barbearia {
  const Barbearia({
    required this.id,
    required this.nome,
    required this.bairro,
    required this.cidade,
    this.fotoUrl,
    this.antecedenciaCancelamentoHoras = 2,
    this.statusAssinatura = StatusAssinatura.teste,
  });

  final String id;
  final String nome;
  final String bairro;
  final String cidade;
  final String? fotoUrl;

  /// Antecedência mínima (horas) para o cliente cancelar/remarcar.
  /// Configurável pelo dono na gestão.
  final int antecedenciaCancelamentoHoras;
  final StatusAssinatura statusAssinatura;

  bool get assinaturaLiberada => statusAssinatura != StatusAssinatura.inadimplente;

  Barbearia copyWith({
    int? antecedenciaCancelamentoHoras,
    StatusAssinatura? statusAssinatura,
  }) {
    return Barbearia(
      id: id,
      nome: nome,
      bairro: bairro,
      cidade: cidade,
      fotoUrl: fotoUrl,
      antecedenciaCancelamentoHoras:
          antecedenciaCancelamentoHoras ?? this.antecedenciaCancelamentoHoras,
      statusAssinatura: statusAssinatura ?? this.statusAssinatura,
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
  });

  final String id;
  final String barbeariaId;
  final String nome;
  final Papel papel;
  final int comissaoPercentual;

  /// Jornada por dia da semana (1=segunda ... 7=domingo):
  /// lista de intervalos [início, fim] em minutos desde a meia-noite.
  final Map<int, List<(int, int)>> jornada;
}

class Servico {
  const Servico({
    required this.id,
    required this.barbeariaId,
    required this.nome,
    required this.duracaoMinutos,
    required this.preco,
  });

  final String id;
  final String barbeariaId;
  final String nome;
  final int duracaoMinutos;
  final double preco;

  Servico copyWith({String? nome, int? duracaoMinutos, double? preco}) {
    return Servico(
      id: id,
      barbeariaId: barbeariaId,
      nome: nome ?? this.nome,
      duracaoMinutos: duracaoMinutos ?? this.duracaoMinutos,
      preco: preco ?? this.preco,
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
    this.status = StatusAgendamento.confirmado,
    this.manual = false,
  });

  final String id;
  final String barbeariaId;
  final String barbeiroId;
  final String servicoId;
  final String clienteNome;
  final DateTime inicio;
  final DateTime fim;
  final StatusAgendamento status;

  /// Criado pelo dono/barbeiro (telefone/presencial), não pelo cliente.
  final bool manual;

  Agendamento copyWith({StatusAgendamento? status}) {
    return Agendamento(
      id: id,
      barbeariaId: barbeariaId,
      barbeiroId: barbeiroId,
      servicoId: servicoId,
      clienteNome: clienteNome,
      inicio: inicio,
      fim: fim,
      status: status ?? this.status,
      manual: manual,
    );
  }
}

/// Preço da assinatura da barbearia: base inclui o dono;
/// cada barbeiro adicional soma. Ver docs/monetizacao.md.
double precoAssinatura({required int totalBarbeiros}) {
  const base = 39.90;
  const adicional = 14.90;
  final extras = totalBarbeiros > 1 ? totalBarbeiros - 1 : 0;
  return base + extras * adicional;
}
