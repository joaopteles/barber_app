/// Intervalos de atendimento de um dia, no modelo do horário de
/// funcionamento do Google: um dia tem um ou mais intervalos
/// (ex.: 09:00–12:00 e 13:00–19:00) ou está fechado. Não existe
/// "pausa": o almoço é o buraco entre dois intervalos.
///
/// Intervalo = (início, fim) em minutos desde a meia-noite.

/// Ordena, descarta intervalos inválidos e funde os que se
/// sobrepõem ou encostam (09–12 + 12–13 vira 09–13).
List<(int, int)> normalizarIntervalos(List<(int, int)> intervalos) {
  final validos = intervalos
      .where((i) => i.$1 >= 0 && i.$2 <= 24 * 60 && i.$1 < i.$2)
      .toList()
    ..sort((a, b) => a.$1.compareTo(b.$1));
  final resultado = <(int, int)>[];
  for (final intervalo in validos) {
    if (resultado.isNotEmpty && intervalo.$1 <= resultado.last.$2) {
      final ultimo = resultado.removeLast();
      resultado.add((
        ultimo.$1,
        intervalo.$2 > ultimo.$2 ? intervalo.$2 : ultimo.$2,
      ));
    } else {
      resultado.add(intervalo);
    }
  }
  return resultado;
}

/// Intervalos editados na tela podem ser salvos? Cada um com
/// início antes do fim e nenhum sobrepondo o vizinho.
bool intervalosValidos(List<(int, int)> intervalos) {
  final ordenados = [...intervalos]..sort((a, b) => a.$1.compareTo(b.$1));
  for (var i = 0; i < ordenados.length; i++) {
    final (inicio, fim) = ordenados[i];
    if (inicio < 0 || fim > 24 * 60 || inicio >= fim) return false;
    if (i > 0 && inicio < ordenados[i - 1].$2) return false;
  }
  return true;
}

/// Copia os intervalos de [origem] para cada dia de [destinos]
/// ("Aplicar a outros dias"). Dia fechado (sem intervalos)
/// aplicado fecha os destinos também.
Map<int, List<(int, int)>> aplicarIntervalosADias(
  Map<int, List<(int, int)>> horarios, {
  required int origem,
  required Iterable<int> destinos,
}) {
  final intervalos = horarios[origem] ?? const <(int, int)>[];
  final resultado = {...horarios};
  for (final dia in destinos) {
    if (dia == origem) continue;
    if (intervalos.isEmpty) {
      resultado.remove(dia);
    } else {
      resultado[dia] = [...intervalos];
    }
  }
  return resultado;
}

/// Converte o formato antigo abre/pausa/volta/fecha para
/// intervalos, sem perder nada: com pausa vira dois intervalos,
/// sem pausa um só, fechado nenhum.
List<(int, int)> intervalosDoFormatoAntigo({
  int? abre,
  int? pausaInicio,
  int? pausaFim,
  int? fecha,
}) {
  if (abre == null || fecha == null || abre >= fecha) return const [];
  if (pausaInicio != null &&
      pausaFim != null &&
      abre < pausaInicio &&
      pausaInicio < pausaFim &&
      pausaFim < fecha) {
    return [(abre, pausaInicio), (pausaFim, fecha)];
  }
  return [(abre, fecha)];
}

int? _minutos(Object? valor) => valor is num ? valor.toInt() : null;

/// Lê intervalos de um documento gravado, aceitando o formato
/// atual (lista de `{inicio, fim}`) e o antigo
/// (`{abre, pausaInicio, pausaFim, fecha}`, com ou sem pausa
/// aninhada) — migração transparente na leitura; ao salvar, o
/// app já grava no formato de intervalos.
List<(int, int)> intervalosDeBruto(Object? bruto) {
  if (bruto is List) {
    final lista = <(int, int)>[];
    for (final item in bruto) {
      if (item is Map) {
        final inicio = _minutos(item['inicio']);
        final fim = _minutos(item['fim']);
        if (inicio != null && fim != null) lista.add((inicio, fim));
      } else if (item is List && item.length >= 2) {
        final inicio = _minutos(item[0]);
        final fim = _minutos(item[1]);
        if (inicio != null && fim != null) lista.add((inicio, fim));
      }
    }
    return normalizarIntervalos(lista);
  }
  if (bruto is Map) {
    if (bruto['fechado'] == true) return const [];
    final pausa = bruto['pausa'];
    return intervalosDoFormatoAntigo(
      abre: _minutos(bruto['abre'] ?? bruto['inicio']),
      pausaInicio: _minutos(
        bruto['pausaInicio'] ??
            bruto['pausaInicioMin'] ??
            (pausa is Map ? pausa['inicio'] : null),
      ),
      pausaFim: _minutos(
        bruto['pausaFim'] ??
            bruto['pausaFimMin'] ??
            bruto['volta'] ??
            (pausa is Map ? pausa['fim'] : null),
      ),
      fecha: _minutos(bruto['fecha'] ?? bruto['fim']),
    );
  }
  return const [];
}

/// A jornada do barbeiro tem algum trecho fora do funcionamento
/// da barbearia? Esse trecho não aparece para o cliente agendar
/// (a grade é a interseção dos dois), então a gestão avisa.
bool jornadaForaDoFuncionamento(
  Map<int, List<(int, int)>> jornada,
  Map<int, List<(int, int)>> funcionamento,
) {
  for (var dia = 1; dia <= 7; dia++) {
    final abertos = normalizarIntervalos(funcionamento[dia] ?? const []);
    for (final turno in normalizarIntervalos(jornada[dia] ?? const [])) {
      final dentro = abertos.any((a) => a.$1 <= turno.$1 && turno.$2 <= a.$2);
      if (!dentro) return true;
    }
  }
  return false;
}
