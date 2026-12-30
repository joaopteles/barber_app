import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:rente/app_state.dart';
import 'package:rente/core/design_system/tokens.dart';
import 'package:rente/data/models.dart';
import 'package:rente/data/repositorio.dart';
import 'package:rente/features/auth/data/auth_fake.dart';
import 'package:rente/features/barbearias/domain/proximidade.dart';
import 'package:rente/features/barbearias/presentation/barbearias_page.dart';
import 'package:rente/features/gestao/presentation/gestao_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _app(Widget filho, {bool dono = false}) {
  final cubit = AppCubit(RepositorioSeed(), AuthRepositoryFake());
  if (dono) {
    cubit.entrar(AuthRepositoryFake.emailDemo, AuthRepositoryFake.senhaDemo);
  }
  return BlocProvider.value(
    value: cubit,
    child: MaterialApp(theme: renteTheme(), home: filho),
  );
}

void _telaAlta(WidgetTester tester) {
  tester.view.physicalSize = const Size(900, 3200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('proximidade (domínio)', () {
    final seed = RepositorioSeed();

    test('distância haversine aproxima Juatuba → Mateus Leme', () {
      final km = distanciaKm(
        const Coordenadas(latitude: -19.9517, longitude: -44.3356),
        const Coordenadas(latitude: -19.9830, longitude: -44.4240),
      );
      expect(km, greaterThan(8));
      expect(km, lessThan(11));
      expect(formatarDistancia(0.85), '850 m');
      expect(formatarDistancia(3.24), '3,2 km');
      expect(formatarDistancia(12.4), '12 km');
    });

    test('com localização ordena por distância, sem coordenadas por último',
        () {
      final listadas = filtrarEOrdenarBarbearias(
        seed.barbearias(),
        minhaLocalizacao:
            const Coordenadas(latitude: -19.9517, longitude: -44.3356),
      );
      expect(
        listadas.map((l) => l.barbearia.nome).toList(),
        ['Dom Corte', 'Studio Ouro', 'Barbearia Central', 'Corte Fino'],
      );
      expect(listadas.first.distanciaKm, lessThan(0.1));
      expect(listadas.last.distanciaKm, isNull);
    });

    test('busca filtra por nome/cidade sem acento', () {
      expect(
        filtrarEOrdenarBarbearias(seed.barbearias(), busca: 'mateus')
            .map((l) => l.barbearia.nome),
        ['Barbearia Central'],
      );
      expect(
        filtrarEOrdenarBarbearias(seed.barbearias(), busca: 'divinopolis')
            .map((l) => l.barbearia.nome),
        ['Corte Fino'],
      );
      expect(
        filtrarEOrdenarBarbearias(seed.barbearias(), busca: 'xyz'),
        isEmpty,
      );
    });

    test('sem localização lista todas em ordem alfabética', () {
      final listadas = filtrarEOrdenarBarbearias(seed.barbearias());
      expect(listadas, hasLength(4));
      expect(listadas.first.barbearia.nome, 'Barbearia Central');
      expect(listadas.every((l) => l.distanciaKm == null), isTrue);
    });

    test('link do mapa usa OpenStreetMap com coordenadas ou busca', () {
      final comCoordenadas = linkMapaBarbearia(seed.barbearias().first);
      expect(comCoordenadas.host, 'www.openstreetmap.org');
      expect(comCoordenadas.queryParameters['mlat'], '-19.951700');
      final semCoordenadas = linkMapaBarbearia(
        seed.barbearias().firstWhere((b) => b.id == 'b4'),
      );
      expect(semCoordenadas.path, '/search');
      expect(semCoordenadas.queryParameters['query'], contains('Corte Fino'));
    });
  });

  testWidgets('lista mostra barbearias com nota, endereço e busca filtra',
      (tester) async {
    _telaAlta(tester);
    await tester.pumpWidget(_app(const BarbeariasPage()));
    await tester.pump();
    expect(find.text('BARBEARIAS'), findsOneWidget);
    expect(find.text('Dom Corte'), findsOneWidget);
    expect(find.text('Studio Ouro'), findsOneWidget);
    expect(find.text('4,7 (6)'), findsOneWidget);
    expect(find.textContaining('Rua das Palmeiras'), findsOneWidget);
    expect(find.text('Perto de mim'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextField, 'Buscar barbearia'),
      'mateus',
    );
    await tester.pump();
    expect(find.text('Barbearia Central'), findsOneWidget);
    expect(find.text('Dom Corte'), findsNothing);
  });

  testWidgets('Perto de mim ordena por distância e mostra km', (tester) async {
    // Tela estreita: 1 coluna, ordem visual = ordem da lista.
    tester.view.physicalSize = const Size(500, 3200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _app(
        BarbeariasPage(
          obterLocalizacao: () async =>
              const Coordenadas(latitude: -19.9517, longitude: -44.3356),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('Perto de mim'));
    await tester.pumpAndSettle();
    expect(find.text('Ordenado por distância'), findsOneWidget);
    // Dom Corte está no ponto; Corte Fino não tem coordenadas.
    expect(find.text('0 m'), findsOneWidget);
    final yDom = tester.getTopLeft(find.text('Dom Corte')).dy;
    final yStudio = tester.getTopLeft(find.text('Studio Ouro')).dy;
    final yCentral = tester.getTopLeft(find.text('Barbearia Central')).dy;
    final yFino = tester.getTopLeft(find.text('Corte Fino')).dy;
    expect(yDom, lessThan(yStudio));
    expect(yStudio, lessThan(yCentral));
    expect(yCentral, lessThan(yFino));
  });

  testWidgets('localização negada avisa e mantém a lista', (tester) async {
    _telaAlta(tester);
    await tester.pumpWidget(
      _app(BarbeariasPage(obterLocalizacao: () async => null)),
    );
    await tester.pump();
    await tester.tap(find.text('Perto de mim'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Não foi possível obter'), findsOneWidget);
    expect(find.text('Dom Corte'), findsOneWidget);
  });

  testWidgets('tocar numa barbearia abre a página dela', (tester) async {
    _telaAlta(tester);
    await tester.pumpWidget(_app(const BarbeariasPage()));
    await tester.pump();
    await tester.tap(find.text('Dom Corte'));
    await tester.pumpAndSettle();
    expect(find.text('DOM CORTE'), findsOneWidget);
    expect(find.text('Agendar horário'), findsWidgets);
  });

  testWidgets('gestão: dono informa endereço e coordenadas', (tester) async {
    _telaAlta(tester);
    await tester.pumpWidget(_app(const GestaoPage(), dono: true));
    await tester.pump();
    await tester.tap(find.text('Gestão'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.widgetWithText(ChoiceChip, 'Ajustes'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'Ajustes'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('LOCALIZAÇÃO'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('Aparece na busca por proximidade'),
        findsOneWidget);
    await tester.tap(find.textContaining('Rua das Palmeiras'));
    await tester.pumpAndSettle();
    expect(find.text('Usar minha localização atual'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextField, 'Endereço'),
      'Rua Nova, 999 · Centro, Juatuba',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Latitude'),
      '-19,960000',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Longitude'),
      '-44,340000',
    );
    await tester.tap(find.text('Salvar localização'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Rua Nova, 999'), findsOneWidget);
    expect(find.text('Localização salva.'), findsOneWidget);
  });

  test('copyWith limpa coordenadas sem mexer no resto', () {
    const b = Barbearia(
      id: 'b1',
      nome: 'Dom Corte',
      bairro: 'Centro',
      cidade: 'Juatuba',
      latitude: -19.95,
      longitude: -44.33,
    );
    final limpa = b.copyWith(limparCoordenadas: true);
    expect(limpa.latitude, isNull);
    expect(limpa.longitude, isNull);
    expect(limpa.nome, 'Dom Corte');
    expect(coordenadasDaBarbearia(limpa), isNull);
  });
}
