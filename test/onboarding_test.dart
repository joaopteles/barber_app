import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:rente/app_state.dart';
import 'package:rente/core/design_system/tokens.dart';
import 'package:rente/data/models.dart';
import 'package:rente/data/repositorio.dart';
import 'package:rente/data/repositorio_firestore.dart';
import 'package:rente/features/auth/data/auth_fake.dart';
import 'package:rente/features/barbearias/presentation/barbearia_page.dart';
import 'package:rente/features/barbearias/presentation/home_page.dart';
import 'package:rente/features/gestao/presentation/gestao_page.dart';
import 'package:rente/features/gestao/presentation/onboarding_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

void _telaAlta(WidgetTester tester) {
  tester.view.physicalSize = const Size(900, 2600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Widget _app(AppCubit cubit, Widget filho) {
  return BlocProvider.value(
    value: cubit,
    child: MaterialApp(theme: renteTheme(), home: filho),
  );
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets(
      'cadastro guiado: nome/foto, equipe com horários, '
      'serviços com foto, até o painel', (tester) async {
    _telaAlta(tester);
    final repo = RepositorioSeed();
    final cubit = AppCubit(repo, AuthRepositoryFake());
    final usuario = await cubit.cadastrarDono(
      nome: 'Ana',
      email: 'ana@exemplo.com',
      senha: 'segredo',
      nomeBarbearia: 'Barbearia da Ana',
    );
    final barbeariaId = usuario.barbeariaId!;
    await tester.pumpWidget(
      _app(cubit, OnboardingPage(barbeariaId: barbeariaId)),
    );
    await tester.pump();

    // Passo 1: nome + foto da barbearia (por URL).
    expect(find.textContaining('Passo 1 de 4'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextField, 'Nome da barbearia'),
      'Ana Cortes',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'URL da foto da barbearia (opcional)'),
      'https://exemplo.com/fachada.jpg',
    );
    await tester.tap(find.text('Continuar'));
    await tester.pumpAndSettle();
    final criada =
        repo.barbearias().where((b) => b.id == barbeariaId).primeiroOuNulo!;
    expect(criada.nome, 'Ana Cortes');
    expect(criada.capaUrl, 'https://exemplo.com/fachada.jpg');
    expect(criada.fotoUrl, 'https://exemplo.com/fachada.jpg');

    // Passo 2: equipe — dona já entra, adiciona outro barbeiro.
    expect(find.textContaining('Passo 2 de 4'), findsOneWidget);
    expect(find.text('Ana'), findsOneWidget);
    await tester.tap(find.text('Adicionar barbeiro'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Nome do barbeiro'),
      'Beto',
    );
    await tester.pump();
    expect(find.text('Horários de Beto', skipOffstage: false), findsOneWidget);
    await tester.tap(find.text('Salvar barbeiro'));
    await tester.pumpAndSettle();
    expect(repo.barbeiros(barbeariaId).map((b) => b.nome),
        containsAll(['Ana', 'Beto']));
    await tester.tap(find.text('Continuar'));
    await tester.pumpAndSettle();

    // Passo 3: serviços padrão editáveis, com foto.
    expect(find.textContaining('Passo 3 de 4'), findsOneWidget);
    expect(find.text('Corte'), findsOneWidget);
    await tester.tap(find.text('Corte'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Preço (R\$)'),
      '45,00',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'URL da foto do serviço (opcional)'),
      'https://exemplo.com/corte.jpg',
    );
    await tester.tap(find.text('Salvar serviço'));
    await tester.pumpAndSettle();
    final corte =
        repo.servicos(barbeariaId).where((s) => s.nome == 'Corte').first;
    expect(corte.preco, 45);
    expect(corte.fotoUrl, 'https://exemplo.com/corte.jpg');
    await tester.tap(find.text('Continuar'));
    await tester.pumpAndSettle();

    // Passo 4: resumo e painel.
    expect(find.textContaining('Passo 4 de 4'), findsOneWidget);
    expect(find.text('Ana Cortes'), findsOneWidget);
    await tester.tap(find.text('Ir para o painel'));
    await tester.pumpAndSettle();
    expect(find.text('Novo agendamento'), findsOneWidget);
  });

  testWidgets('Ajustes: nome e foto editáveis depois do cadastro',
      (tester) async {
    _telaAlta(tester);
    final repo = RepositorioSeed();
    final cubit = AppCubit(repo, AuthRepositoryFake());
    cubit.entrar(AuthRepositoryFake.emailDemo, AuthRepositoryFake.senhaDemo);
    await tester.pumpWidget(_app(cubit, const GestaoPage()));
    await tester.pump();
    await tester.tap(find.text('Ajustes'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nome e foto'));
    await tester.pumpAndSettle();
    expect(find.text('Salvar nome e foto'), findsOneWidget);
    expect(find.text('Refazer cadastro guiado'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextField, 'Nome da barbearia'),
      'Dom Corte Novo',
    );
    await tester.tap(find.text('Salvar nome e foto'));
    await tester.pumpAndSettle();
    expect(
      repo.barbearias().where((b) => b.id == 'b1').primeiroOuNulo!.nome,
      'Dom Corte Novo',
    );
  });

  test('foto do serviço vai e volta na serialização Firestore', () {
    const servico = Servico(
      id: 's9',
      barbeariaId: 'b1',
      nome: 'Corte',
      duracaoMinutos: 30,
      preco: 40,
      fotoUrl: 'https://exemplo.com/corte.jpg',
    );
    final volta = servicoDeMap('s9', servicoParaMap(servico));
    expect(volta.fotoUrl, 'https://exemplo.com/corte.jpg');
    // Documento antigo sem foto continua válido.
    final antigo = servicoDeMap('s9', {
      'barbeariaId': 'b1',
      'nome': 'Corte',
      'duracaoMinutos': 30,
      'preco': 40,
    });
    expect(antigo.fotoUrl, isNull);
  });

  testWidgets('home avisa atendimento para avaliar', (tester) async {
    _telaAlta(tester);
    final cubit = AppCubit(RepositorioSeed(), AuthRepositoryFake());
    await tester.pumpWidget(_app(cubit, const HomePage()));
    await tester.pump();
    expect(find.textContaining('para avaliar'), findsOneWidget);
  });

  testWidgets('página da barbearia mostra caminho para avaliar',
      (tester) async {
    _telaAlta(tester);
    final cubit = AppCubit(RepositorioSeed(), AuthRepositoryFake());
    await tester.pumpWidget(
      _app(cubit, const BarbeariaPage(slug: 'domcorte')),
    );
    await tester.pump();
    expect(find.text('Avalie seu atendimento aqui'), findsOneWidget);
    await tester.tap(find.text('Avalie seu atendimento aqui'));
    await tester.pumpAndSettle();
    expect(find.text('Avaliar agora'), findsOneWidget);
  });
}
