import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:navalha/app_state.dart';
import 'package:navalha/core/design_system/tokens.dart';
import 'package:navalha/data/repositorio.dart';
import 'package:navalha/features/agendamento/presentation/confirmacao_page.dart';
import 'package:navalha/features/auth/data/auth_fake.dart';
import 'package:navalha/features/barbearias/presentation/barbearia_page.dart';
import 'package:navalha/features/gestao/presentation/gestao_page.dart';
import 'package:navalha/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void _telaAlta(WidgetTester tester) {
  tester.view.physicalSize = const Size(900, 2600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Widget _app(Widget filho) {
  return BlocProvider(
    create: (_) => AppCubit(RepositorioSeed(), AuthRepositoryFake()),
    child: MaterialApp(theme: navalhaTheme(), home: filho),
  );
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('home mostra a marca e a entrada pelo link da Dom Corte',
      (tester) async {
    _telaAlta(tester);
    await tester.pumpWidget(const NavalhaApp());
    await tester.pump();
    expect(find.text('NAVALHA'), findsWidgets);
    expect(find.text('Dom Corte'), findsWidgets);
    expect(find.text('SOU CLIENTE'), findsOneWidget);
    expect(find.text('SOU BARBEARIA'), findsOneWidget);
    expect(find.textContaining('AMBIENTE QA'), findsOneWidget);
    expect(find.text('https://joaopteles.github.io/barber_app/#/b/domcorte'),
        findsOneWidget);
  });

  testWidgets('página da barbearia pelo slug tem identidade e serviços',
      (tester) async {
    _telaAlta(tester);
    await tester.pumpWidget(_app(const BarbeariaPage(slug: 'domcorte')));
    await tester.pump();
    expect(find.text('DOM CORTE'), findsOneWidget);
    expect(find.text('ÁREA DO CLIENTE'), findsOneWidget);
    expect(find.textContaining('4,9'), findsWidgets);
    await tester.scrollUntilVisible(
      find.text('Corte + Barba'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Corte + Barba'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Agendar horário'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Agendar horário'), findsOneWidget);
  });

  testWidgets('slug inexistente mostra erro amigável', (tester) async {
    _telaAlta(tester);
    await tester.pumpWidget(_app(const BarbeariaPage(slug: 'naoexiste')));
    await tester.pump();
    expect(find.text('Barbearia não encontrada'), findsOneWidget);
  });

  testWidgets('confirmação mostra resumo e pagamento no local', (tester) async {
    await tester.pumpWidget(
      _app(const ConfirmacaoPage(barbeariaId: 'b1', agendamentoId: 'ag2')),
    );
    await tester.pump();
    expect(find.textContaining('TÁ AGENDADO'), findsOneWidget);
    expect(find.textContaining('no local'), findsWidgets);
    await tester.scrollUntilVisible(
      find.text('Adicionar ao calendário'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Adicionar ao calendário'), findsOneWidget);
    expect(find.text('Remarcar'), findsOneWidget);
    expect(find.text('Cancelar'), findsOneWidget);
  });

  testWidgets('painel do dono mostra faturamento e abas', (tester) async {
    _telaAlta(tester);
    await tester.pumpWidget(_app(const GestaoPage()));
    await tester.pump();
    expect(find.text('PAINEL DO DIA'), findsOneWidget);
    expect(find.text('PAINEL DA BARBEARIA'), findsOneWidget);
    expect(find.text('Faturamento previsto'), findsOneWidget);
    expect(find.text('Meu link'), findsOneWidget);
    expect(find.text('Gestão'), findsOneWidget);
  });

  testWidgets('escolha Sou cliente leva para a área do cliente',
      (tester) async {
    _telaAlta(tester);
    await tester.pumpWidget(const NavalhaApp());
    await tester.pump();
    await tester.tap(find.text('Agendar na Dom Corte'));
    await tester.pumpAndSettle();
    expect(find.text('ÁREA DO CLIENTE'), findsOneWidget);
    expect(find.text('DOM CORTE'), findsOneWidget);
  });

  testWidgets('aba Meu link mostra o link público e copiar', (tester) async {
    _telaAlta(tester);
    await tester.pumpWidget(_app(const GestaoPage()));
    await tester.pump();
    await tester.tap(find.text('Meu link'));
    await tester.pump();
    expect(find.text('https://joaopteles.github.io/barber_app/#/b/domcorte'),
        findsOneWidget);
    expect(find.text('Copiar link'), findsOneWidget);
  });
}
