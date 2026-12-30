import '../domain/proximidade.dart';

/// Fora da web não há Geolocation API do navegador.
Future<Coordenadas?> obterLocalizacaoAtual() async => null;
