import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/feriados.dart';

/// Busca o JSON bruto dos feriados de um ano. Injetável para
/// teste (resposta fake, falha simulada).
typedef BuscadorFeriados = Future<String> Function(int ano);

Future<String> _buscarNaBrasilApi(int ano) async {
  final resposta = await http
      .get(Uri.parse('https://brasilapi.com.br/api/feriados/v1/$ano'))
      .timeout(const Duration(seconds: 10));
  if (resposta.statusCode != 200) {
    throw StateError('BrasilAPI respondeu ${resposta.statusCode}.');
  }
  return resposta.body;
}

/// Feriados nacionais do [ano] com cache local: resposta boa
/// fica guardada no aparelho e é reusada por 30 dias, sem bater
/// na API toda vez que a gestão abre. Se a API falhar, usa o
/// cache mesmo vencido; sem cache, devolve lista vazia — o
/// calendário continua funcionando, só sem as marcações.
Future<List<Feriado>> buscarFeriados(
  int ano, {
  BuscadorFeriados? buscador,
  DateTime? agora,
}) async {
  final prefs = await SharedPreferences.getInstance();
  final chaveJson = 'rente_feriados_$ano';
  final chaveQuando = 'rente_feriados_${ano}_em';
  final cache = prefs.getString(chaveJson);
  final quando = prefs.getInt(chaveQuando);
  final referencia = agora ?? DateTime.now();
  if (cache != null && quando != null) {
    final idade = referencia.difference(
      DateTime.fromMillisecondsSinceEpoch(quando),
    );
    if (idade < const Duration(days: 30)) {
      try {
        return parseFeriados(cache);
      } catch (_) {
        // Cache estragado: tenta a API abaixo.
      }
    }
  }
  try {
    final json = await (buscador ?? _buscarNaBrasilApi)(ano);
    final feriados = parseFeriados(json);
    await prefs.setString(chaveJson, json);
    await prefs.setInt(chaveQuando, referencia.millisecondsSinceEpoch);
    return feriados;
  } catch (_) {
    if (cache != null) {
      try {
        return parseFeriados(cache);
      } catch (_) {
        return const [];
      }
    }
    return const [];
  }
}
