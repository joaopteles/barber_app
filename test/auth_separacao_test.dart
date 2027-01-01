import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:rente/app_state.dart';
import 'package:rente/core/design_system/tokens.dart';
import 'package:rente/data/repositorio.dart';
import 'package:rente/features/auth/data/auth_fake.dart';
import 'package:rente/features/auth/presentation/login_page.dart';
import 'package:rente/features/barbearias/presentation/home_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _app(AppCubit cubit, Widget filho) {
  return BlocProvider.value(
    value: cubit,
    child: MaterialApp(theme: renteTheme(), home: filho),
  );
}

void _telaAlta(WidgetTester tester) {
  tester.view.physicalSize = const Size(900, 2600);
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

  testWidgets('cliente logado em Sou barbeiro cria a dele e cai no cadastro guiado',
      (tester) async {
    _telaAlta(tester);
    final cubit = AppCubit(RepositorioSeed(), AuthRepositoryFake());
    await cubit.cadastrarCliente(
      nome: 'Ana',
      email: 'ana@exemplo.com',
      senha: 'segredo',
    );
    await tester.pumpWidget(_app(cubit, const HomePage()));
    await tester.pump();

    expect(find.text('Criar minha barbearia'), findsOneWidget);
    await tester.tap(find.text('SOU BARBEIRO').first);
    await tester.pumpAndSettle();

    // Conta de cliente identificada, com caminho claro.
    expect(find.text('Conta de cliente'), findsOneWidget);
    expect(find.textContaining('conta de cliente'), findsWidgets);
    expect(find.text('Trocar de conta'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextField, 'Nome da barbearia'),
      'Barbearia da Ana',
    );
    await tester.tap(find.text('Criar minha barbearia'));
    await tester.pumpAndSettle();

    expect(cubit.state.ehDono, isTrue);
    // Cai no cadastro guiado (nome/foto, equipe, serviços).
    expect(find.text('Cadastrar barbearia'), findsOneWidget);
    expect(find.textContaining('Passo 1 de 4'), findsOneWidget);
    expect(find.text('Foto da barbearia'), findsWidgets);
    await tester.tap(find.text('Pular e ir ao painel'));
    await tester.pumpAndSettle();
    expect(find.text('Novo agendamento'), findsOneWidget);
  });

  testWidgets('dono logado em Sou barbeiro abre o painel direto',
      (tester) async {
    _telaAlta(tester);
    final cubit = AppCubit(RepositorioSeed(), AuthRepositoryFake());
    await cubit.cadastrarDono(
      nome: 'Beto',
      email: 'beto@exemplo.com',
      senha: 'segredo',
      nomeBarbearia: 'Barbearia do Beto',
    );
    await tester.pumpWidget(_app(cubit, const HomePage()));
    await tester.pump();

    expect(find.text('Abrir painel'), findsOneWidget);
    await tester.tap(find.text('SOU BARBEIRO').first);
    await tester.pumpAndSettle();
    expect(find.text('Novo agendamento'), findsOneWidget);
  });

  testWidgets('deslogado em Sou barbeiro vê área da barbearia e entra',
      (tester) async {
    _telaAlta(tester);
    final cubit = AppCubit(RepositorioSeed(), AuthRepositoryFake());
    await tester.pumpWidget(_app(cubit, const HomePage()));
    await tester.pump();

    await tester.tap(find.text('SOU BARBEIRO').first);
    await tester.pumpAndSettle();
    expect(find.text('Área da barbearia'), findsOneWidget);
    expect(
      find.text('Entrar para gerenciar sua barbearia.'),
      findsOneWidget,
    );

    // Conta demo do dono entra e cai no painel.
    await tester.enterText(
      find.widgetWithText(TextField, 'E-mail'),
      AuthRepositoryFake.emailDemo,
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Senha'),
      AuthRepositoryFake.senhaDemo,
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Entrar'));
    await tester.pumpAndSettle();
    expect(cubit.state.ehDono, isTrue);
    expect(find.text('Novo agendamento'), findsOneWidget);
  });

  testWidgets(
      'conta de cliente entrando pela área da barbearia não some: '
      'fica na conta com caminho', (tester) async {
    _telaAlta(tester);
    final auth = AuthRepositoryFake();
    await auth.cadastrarCliente(
      nome: 'Ana',
      email: 'ana@exemplo.com',
      senha: 'segredo',
    );
    await auth.sair();
    final cubit = AppCubit(RepositorioSeed(), auth);
    await tester.pumpWidget(_app(cubit, const LoginPage()));
    await tester.pump();

    await tester.enterText(
      find.widgetWithText(TextField, 'E-mail'),
      'ana@exemplo.com',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Senha'),
      'segredo',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Entrar'));
    await tester.pumpAndSettle();

    expect(cubit.state.ehCliente, isTrue);
    expect(find.text('Minha conta'), findsOneWidget);
    expect(find.text('Criar minha barbearia'), findsOneWidget);
    expect(find.text('Trocar de conta'), findsOneWidget);

    // Trocar de conta volta ao formulário da área da barbearia.
    await tester.tap(find.text('Trocar de conta'));
    await tester.pumpAndSettle();
    expect(cubit.state.logado, isFalse);
    expect(find.text('Área da barbearia'), findsOneWidget);
  });

  testWidgets('dono entrando pela área do cliente volta, sem virar cliente',
      (tester) async {
    _telaAlta(tester);
    final auth = AuthRepositoryFake();
    final cubit = AppCubit(RepositorioSeed(), auth);
    await cubit.cadastrarDono(
      nome: 'Beto',
      email: 'beto@exemplo.com',
      senha: 'segredo',
      nomeBarbearia: 'Barbearia do Beto',
    );
    await cubit.sair();
    await tester.pumpWidget(
      _app(
        cubit,
        Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: FilledButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const LoginPage(comoCliente: true),
                  ),
                ),
                child: const Text('abrir'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
    expect(find.text('Área do cliente'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextField, 'E-mail'),
      'beto@exemplo.com',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Senha'),
      'segredo',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Entrar'));
    await tester.pumpAndSettle();

    expect(find.text('abrir'), findsOneWidget);
    expect(cubit.state.ehDono, isTrue);
    expect(cubit.state.ehCliente, isFalse);
  });
}
