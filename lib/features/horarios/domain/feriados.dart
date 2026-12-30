import 'dart:convert';

import '../../../data/models.dart';

/// Feriado nacional (feature 22), vindo da BrasilAPI
/// (`/api/feriados/v1/{ano}`, pública e sem chave). A API cobre
/// só feriados nacionais; estaduais/municipais o dono adiciona
/// manualmente como exceção no calendário.
class Feriado {
  const Feriado({required this.data, required this.nome});

  /// Dia do feriado (só a data importa).
  final DateTime data;
  final String nome;

  String get chave => chaveData(data);
}

/// Lê a resposta da BrasilAPI: lista de
/// `{date: "2027-01-01", name: "Confraternização mundial", ...}`.
/// Item malformado é ignorado; JSON inválido lança
/// [FormatException] para quem chama tratar como falha da API.
List<Feriado> parseFeriados(String json) {
  final bruto = jsonDecode(json);
  if (bruto is! List) {
    throw const FormatException('Resposta de feriados inesperada.');
  }
  final feriados = <Feriado>[];
  for (final item in bruto) {
    if (item is! Map) continue;
    final data = DateTime.tryParse('${item['date'] ?? ''}');
    final nome = '${item['name'] ?? ''}'.trim();
    if (data == null || nome.isEmpty) continue;
    feriados.add(Feriado(
      data: DateTime(data.year, data.month, data.day),
      nome: nome,
    ));
  }
  feriados.sort((a, b) => a.data.compareTo(b.data));
  return feriados;
}

/// Feriados ainda sem decisão do dono (sem exceção registrada
/// naquela data). Nada fecha sozinho: a gestão oferece fechar
/// e o dono confirma.
List<Feriado> feriadosPendentes(
  Barbearia barbearia,
  List<Feriado> feriados,
) =>
    feriados
        .where((f) => !barbearia.excecoesHorario.containsKey(f.chave))
        .toList();

/// Aplica "fechado" aos feriados pendentes, preservando as
/// exceções que o dono já decidiu (abrir num feriado continua
/// aberto). Retorna a barbearia atualizada.
Barbearia fecharNosFeriados(Barbearia barbearia, List<Feriado> feriados) {
  final excecoes = {...barbearia.excecoesHorario};
  for (final feriado in feriadosPendentes(barbearia, feriados)) {
    excecoes[feriado.chave] = ExcecaoHorario(
      tipo: TipoExcecaoHorario.fechado,
      motivo: feriado.nome,
    );
  }
  return barbearia.copyWith(excecoesHorario: excecoes);
}
