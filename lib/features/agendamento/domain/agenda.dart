import '../../../data/models.dart';

/// Gera os horários livres de um barbeiro num dia, respeitando a jornada,
/// a duração do serviço e os agendamentos confirmados existentes.
/// Passo de 10 minutos entre inícios possíveis.
///
/// Por padrão só horários futuros (fluxo do cliente). Com
/// [permitirPassado] (agendamento manual do dono, para registrar
/// atendimento já feito), horários passados também entram — mas
/// jornada, pausa, duração e conflito continuam valendo.
List<DateTime> horariosLivres({
  required Barbeiro barbeiro,
  required Servico servico,
  required DateTime dia,
  required List<Agendamento> agendamentos,
  DateTime? agora,
  int passoMinutos = 10,
  bool permitirPassado = false,
}) {
  final intervalos = barbeiro.jornada[dia.weekday] ?? const <(int, int)>[];
  final ocupados = agendamentos
      .where((a) =>
          a.barbeiroId == barbeiro.id &&
          a.status == StatusAgendamento.confirmado)
      .toList();
  final limite = agora ?? DateTime.now();
  final livres = <DateTime>[];

  for (final (inicioMin, fimMin) in intervalos) {
    var cursor = inicioMin;
    while (cursor + servico.duracaoMinutos <= fimMin) {
      final inicio =
          DateTime(dia.year, dia.month, dia.day).add(Duration(minutes: cursor));
      final fim = inicio.add(Duration(minutes: servico.duracaoMinutos));
      final conflita = ocupados.any(
        (a) => inicio.isBefore(a.fim) && a.inicio.isBefore(fim),
      );
      if (!conflita && (permitirPassado || inicio.isAfter(limite))) {
        livres.add(inicio);
      }
      cursor += passoMinutos;
    }
  }
  return livres;
}

/// Cliente pode cancelar/remarcar se faltar pelo menos a antecedência
/// configurada pela barbearia.
bool podeCancelar({
  required Agendamento agendamento,
  required Barbearia barbearia,
  DateTime? agora,
}) {
  if (agendamento.status != StatusAgendamento.confirmado) return false;
  final limite = (agora ?? DateTime.now())
      .add(Duration(hours: barbearia.antecedenciaCancelamentoHoras));
  return !agendamento.inicio.isBefore(limite);
}
