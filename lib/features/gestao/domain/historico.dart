import '../../../data/models.dart';

/// Check-in, serviço extra e histórico (feature 17): regras de
/// valor/receita/comissão e agregações por cliente e por
/// barbeiro. Só o dono vê histórico — a tela mora na área do
/// dono e as regras do Firestore só listam agendamentos para o
/// dono da barbearia ou para o próprio cliente.

/// Rótulo curto do status para selo no card da agenda.
String rotuloStatus(StatusAgendamento status) => switch (status) {
      StatusAgendamento.confirmado => 'Confirmado',
      StatusAgendamento.compareceu => 'Compareceu',
      StatusAgendamento.concluido => 'Concluído',
      StatusAgendamento.falta => 'Faltou',
      StatusAgendamento.cancelado => 'Cancelado',
    };

/// Entra na receita/comissão: confirmado (previsto), compareceu
/// e concluído. Falta e cancelado não geram valor.
bool contaReceita(StatusAgendamento status) =>
    status == StatusAgendamento.confirmado ||
    status == StatusAgendamento.compareceu ||
    status == StatusAgendamento.concluido;

/// Valor do atendimento (serviço + extras); falta/cancelado = 0.
double valorAtendimento(Agendamento a, List<Servico> servicos) {
  if (!contaReceita(a.status)) return 0;
  final servico = servicos.where((s) => s.id == a.servicoId).primeiroOuNulo;
  return a.valorTotal(servico?.preco ?? 0);
}

/// Identidade do cliente no histórico: conta, senão WhatsApp,
/// senão nome. Assim manual e agendamento com conta do mesmo
/// cliente caem no mesmo histórico quando o telefone bate.
String chaveCliente(Agendamento a) {
  if (a.clienteUid != null && a.clienteUid!.isNotEmpty) {
    return 'uid:${a.clienteUid}';
  }
  final digitos = a.clienteTelefone.replaceAll(RegExp(r'\D'), '');
  if (digitos.isNotEmpty) return 'tel:$digitos';
  return 'nome:${a.clienteNome.trim().toLowerCase()}';
}

class HistoricoCliente {
  const HistoricoCliente({
    required this.nome,
    required this.telefone,
    required this.atendimentos,
    required this.faltas,
    required this.concluidos,
    required this.totalGasto,
  });

  final String nome;
  final String telefone;

  /// Todos os agendamentos do cliente (sem cancelados), mais
  /// recentes primeiro: passados, faltas e futuros.
  final List<Agendamento> atendimentos;
  final int faltas;
  final int concluidos;

  /// Soma do que já foi concluído (serviço + extras).
  final double totalGasto;

  DateTime? get ultimaVisita => atendimentos
      .where((a) => a.status == StatusAgendamento.concluido)
      .map((a) => a.inicio)
      .primeiroOuNulo;
}

HistoricoCliente _montarHistorico(
  List<Agendamento> doCliente,
  List<Servico> servicos,
) {
  final ordenados = doCliente
      .where((a) => a.status != StatusAgendamento.cancelado)
      .toList()
    ..sort((a, b) => b.inicio.compareTo(a.inicio));
  final referencia = ordenados.primeiroOuNulo;
  return HistoricoCliente(
    nome: referencia?.clienteNome ?? '',
    telefone: referencia?.clienteTelefone ?? '',
    atendimentos: ordenados,
    faltas: ordenados.where((a) => a.status == StatusAgendamento.falta).length,
    concluidos:
        ordenados.where((a) => a.status == StatusAgendamento.concluido).length,
    totalGasto: ordenados
        .where((a) => a.status == StatusAgendamento.concluido)
        .fold<double>(0, (soma, a) => soma + valorAtendimento(a, servicos)),
  );
}

/// Histórico do cliente de [referencia] dentro da barbearia:
/// mesmo cliente por conta ou pelo mesmo WhatsApp (manual e
/// com conta se juntam quando o telefone é o mesmo).
HistoricoCliente historicoDoCliente(
  List<Agendamento> agendamentos,
  Agendamento referencia,
  List<Servico> servicos,
) {
  final chave = chaveCliente(referencia);
  final digitos = referencia.clienteTelefone.replaceAll(RegExp(r'\D'), '');
  final doCliente = agendamentos.where((a) {
    if (chaveCliente(a) == chave) return true;
    // Conta vinculada depois: uid presente, mas telefone igual.
    return digitos.isNotEmpty &&
        a.clienteTelefone.replaceAll(RegExp(r'\D'), '') == digitos;
  }).toList();
  return _montarHistorico(doCliente, servicos);
}

/// Carga de um barbeiro num período, para balancear a agenda.
class CargaBarbeiro {
  const CargaBarbeiro({
    required this.barbeiro,
    required this.atendimentos,
    required this.receita,
    required this.comissao,
    required this.faltas,
    required this.concluidos,
  });

  final Barbeiro barbeiro;

  /// Atendimentos que contam receita no período.
  final int atendimentos;
  final double receita;

  /// Comissão do barbeiro sobre a receita (serviço + extras).
  final double comissao;
  final int faltas;
  final int concluidos;
}

/// Carga por barbeiro no período [inicio, fim), na ordem da
/// equipe. Receita inclui extras; comissão usa o % cadastrado.
List<CargaBarbeiro> cargaEquipe({
  required List<Barbeiro> equipe,
  required List<Agendamento> agendamentos,
  required List<Servico> servicos,
  required DateTime inicio,
  required DateTime fim,
}) {
  return [
    for (final barbeiro in equipe)
      () {
        final doPeriodo = agendamentos.where((a) =>
            a.barbeiroId == barbeiro.id &&
            !a.inicio.isBefore(inicio) &&
            a.inicio.isBefore(fim));
        final receita = doPeriodo.fold<double>(
            0, (soma, a) => soma + valorAtendimento(a, servicos));
        return CargaBarbeiro(
          barbeiro: barbeiro,
          atendimentos: doPeriodo.where((a) => contaReceita(a.status)).length,
          receita: receita,
          comissao: receita * barbeiro.comissaoPercentual / 100,
          faltas: doPeriodo
              .where((a) => a.status == StatusAgendamento.falta)
              .length,
          concluidos: doPeriodo
              .where((a) => a.status == StatusAgendamento.concluido)
              .length,
        );
      }(),
  ];
}

/// Histórico de um barbeiro: atendimentos recentes (sem
/// cancelados), mais recentes primeiro.
List<Agendamento> atendimentosDoBarbeiro(
  List<Agendamento> agendamentos,
  String barbeiroId,
) =>
    agendamentos
        .where((a) =>
            a.barbeiroId == barbeiroId &&
            a.status != StatusAgendamento.cancelado)
        .toList()
      ..sort((a, b) => b.inicio.compareTo(a.inicio));
