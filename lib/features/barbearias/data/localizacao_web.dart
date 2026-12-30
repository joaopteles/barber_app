import 'dart:convert';
import 'dart:js_interop';

import '../domain/proximidade.dart';

/// Ponte com `window.renteLocalizacaoAtual` em `web/index.html`
/// (Geolocation API): devolve JSON `{latitude, longitude}` ou
/// null (permissão negada, sem suporte ou timeout).
@JS('renteLocalizacaoAtual')
external JSPromise<JSString?> _localizacaoAtual();

Future<Coordenadas?> obterLocalizacaoAtual() async {
  try {
    final bruto = (await _localizacaoAtual().toDart)?.toDart;
    if (bruto == null || bruto.isEmpty) return null;
    final mapa = jsonDecode(bruto) as Map<String, dynamic>;
    final coordenadas = Coordenadas(
      latitude: (mapa['latitude'] as num).toDouble(),
      longitude: (mapa['longitude'] as num).toDouble(),
    );
    return coordenadas.valida ? coordenadas : null;
  } catch (_) {
    return null;
  }
}
