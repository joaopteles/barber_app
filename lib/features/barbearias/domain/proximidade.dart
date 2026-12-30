import 'dart:math';

import '../../../data/models.dart';

/// Coordenada geográfica simples (latitude/longitude em graus).
/// Usada para a localização do cliente (navegador) e da barbearia
/// (cadastro do dono), sem depender de API de mapa paga.
class Coordenadas {
  const Coordenadas({required this.latitude, required this.longitude});

  final double latitude;
  final double longitude;

  bool get valida =>
      latitude >= -90 &&
      latitude <= 90 &&
      longitude >= -180 &&
      longitude <= 180;
}

/// Coordenadas cadastradas da barbearia, se houver e forem válidas.
Coordenadas? coordenadasDaBarbearia(Barbearia barbearia) {
  final lat = barbearia.latitude;
  final lng = barbearia.longitude;
  if (lat == null || lng == null) return null;
  final coordenadas = Coordenadas(latitude: lat, longitude: lng);
  return coordenadas.valida ? coordenadas : null;
}

/// Distância aproximada em linha reta (haversine), em km.
/// É estimativa para ordenar por proximidade, não rota de rua.
double distanciaKm(Coordenadas a, Coordenadas b) {
  const raioTerraKm = 6371.0;
  double rad(double graus) => graus * pi / 180;
  final dLat = rad(b.latitude - a.latitude);
  final dLng = rad(b.longitude - a.longitude);
  final h = sin(dLat / 2) * sin(dLat / 2) +
      cos(rad(a.latitude)) *
          cos(rad(b.latitude)) *
          sin(dLng / 2) *
          sin(dLng / 2);
  return 2 * raioTerraKm * asin(min(1, sqrt(h)));
}

/// Barbearia da lista pública com a distância até o cliente,
/// quando os dois lados têm coordenadas.
class BarbeariaListada {
  const BarbeariaListada({required this.barbearia, this.distanciaKm});

  final Barbearia barbearia;

  /// Null sem localização do cliente ou sem coordenadas da
  /// barbearia: ela continua na lista, depois das com distância.
  final double? distanciaKm;
}

String _normalizar(String texto) {
  const acentos = {
    'á': 'a',
    'à': 'a',
    'â': 'a',
    'ã': 'a',
    'é': 'e',
    'ê': 'e',
    'í': 'i',
    'ó': 'o',
    'ô': 'o',
    'õ': 'o',
    'ú': 'u',
    'ü': 'u',
    'ç': 'c',
  };
  var s = texto.toLowerCase();
  acentos.forEach((k, v) => s = s.replaceAll(k, v));
  return s;
}

/// Filtra por nome/bairro/cidade/endereço (sem acento) e ordena:
/// com [minhaLocalizacao], mais perto primeiro e sem coordenadas
/// por último; sem localização, ordem alfabética.
List<BarbeariaListada> filtrarEOrdenarBarbearias(
  List<Barbearia> barbearias, {
  String busca = '',
  Coordenadas? minhaLocalizacao,
}) {
  final termo = _normalizar(busca.trim());
  final filtradas = barbearias.where((b) {
    if (termo.isEmpty) return true;
    final texto = _normalizar(
      '${b.nome} ${b.bairro} ${b.cidade} ${b.endereco} ${b.slug}',
    );
    return texto.contains(termo);
  }).map((b) {
    final coordenadas = coordenadasDaBarbearia(b);
    return BarbeariaListada(
      barbearia: b,
      distanciaKm: (minhaLocalizacao == null || coordenadas == null)
          ? null
          : distanciaKm(minhaLocalizacao, coordenadas),
    );
  }).toList();

  filtradas.sort((a, b) {
    if (minhaLocalizacao != null) {
      final da = a.distanciaKm;
      final db = b.distanciaKm;
      if (da != null && db != null) {
        final porDistancia = da.compareTo(db);
        if (porDistancia != 0) return porDistancia;
      } else if (da != null) {
        return -1;
      } else if (db != null) {
        return 1;
      }
    }
    return _normalizar(a.barbearia.nome)
        .compareTo(_normalizar(b.barbearia.nome));
  });
  return filtradas;
}

/// "850 m", "3,2 km", "12 km" — curto para o card.
String formatarDistancia(double km) {
  if (km < 1) return '${(km * 1000).round()} m';
  if (km < 10) return '${km.toStringAsFixed(1).replaceAll('.', ',')} km';
  return '${km.round()} km';
}

/// Link do mapa (OpenStreetMap, sem chave nem billing): com
/// coordenadas abre no ponto; sem, busca pelo endereço/nome.
Uri linkMapaBarbearia(Barbearia barbearia) {
  final coordenadas = coordenadasDaBarbearia(barbearia);
  if (coordenadas != null) {
    final lat = coordenadas.latitude.toStringAsFixed(6);
    final lng = coordenadas.longitude.toStringAsFixed(6);
    return Uri.parse(
      'https://www.openstreetmap.org/?mlat=$lat&mlon=$lng#map=16/$lat/$lng',
    );
  }
  final consulta = [
    barbearia.nome,
    if (barbearia.endereco.isNotEmpty) barbearia.endereco,
    barbearia.cidade,
  ].where((p) => p.trim().isNotEmpty).join(', ');
  return Uri.https('www.openstreetmap.org', '/search', {'query': consulta});
}
