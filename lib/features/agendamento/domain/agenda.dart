import '../../../data/models.dart';
import '../../horarios/domain/intervalos.dart';

/// Interseção de dois conjuntos de intervalos [início, fim] em
/// minutos: onde os dois estão abertos ao mesmo tempo.
List<(int, int)> intersecaoIntervalos(
  List<(int, int)> a,
  List<(int, int)> b,
) {
  final resultado = <(int, int)>[];
  for (final (aInicio, aFim) in a) {
    for (final (bInicio, bFim) in b) {
      final inicio = aInicio > bInicio ? aInicio : bInicio;
      final fim = aFim < bFim ? aFim : bFim;
      if (inicio < fim) resultado.add((inicio, fim));
    }
  }
  resultado.sort((x, y) => x.$1.compareTo(y.$1));
  return resultado;
}

/// Gera os horários livres de um barbeiro num dia, respeitando a jornada,
/// a duração do serviço e os agendamentos confirmados existentes.
/// Passo de 10 minutos entre inícios possíveis.
///
/// Com [barbearia], a grade é a interseção da jornada do barbeiro
/// com o funcionamento da barbearia naquele dia (feature 22):
/// fora do horário de abertura/fechamento, em dia fechado ou
/// feriado fechado não há horário; em dia de horário especial,
/// só dentro dele.
///
/// Por padrão só horários futuros (fluxo do cliente). Com
/// [permitirPassado] (agendamento manual do dono, para registrar
/// atendimento já feito), horários passados também entram — mas
/// jornada, funcionamento, duração e conflito continuam
/// valendo.
List<DateTime> horariosLivres({
  required Barbeiro barbeiro,
  required Servico servico,
  required DateTime dia,
  required List<Agendamento> agendamentos,
  Barbearia? barbearia,
  DateTime? agora,
  int passoMinutos = 10,
  bool permitirPassado = false,
}) {
  final jornada =
      normalizarIntervalos(barbeiro.jornada[dia.weekday] ?? const []);
  final intervalos = barbearia == null
      ? jornada
      : intersecaoIntervalos(
          jornada,
          normalizarIntervalos(barbearia.intervalosNoDia(dia)),
        );
  // Confirmado e compareceu (check-in) ocupam; falta/cancelado
  // liberam o horário (feature 17).
  final ocupados = agendamentos
      .where((a) => a.barbeiroId == barbeiro.id && a.ocupaHorario)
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
