import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:rente/app_state.dart';
import 'package:rente/core/design_system/tokens.dart';
import 'package:rente/data/repositorio.dart';
import 'package:rente/features/auth/data/auth_fake.dart';
import 'package:rente/features/gestao/domain/historico.dart';
import 'package:rente/features/gestao/presentation/gestao_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _appDono(RepositorioSeed repo) {
  final cubit = AppCubit(repo, AuthRepositoryFake());
  cubit.entrar(AuthRepositoryFake.emailDemo, AuthRepositoryFake.senhaDemo);
  return BlocProvider.value(
    value: cubit,
    child: MaterialApp(theme: renteTheme(), home: const GestaoPage()),
  );
}

void _telaAlta(WidgetTester tester) {
  tester.view.physicalSize = const Size(900, 3200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> _abrirGestao(WidgetTester tester) async {
  await tester.tap(find.text('Ajustes'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Equipe e comissões'));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('editar comissão muda o cálculo da carga', () {
    final repo = RepositorioSeed();
    final agora = DateTime.now();
    final inicioSemana =
        DateTime(agora.year, agora.month, agora.day - (agora.weekday - 1));
    List<CargaBarbeiro> cargas() => cargaEquipe(
          equipe: repo.barbeiros('b1'),
          agendamentos: repo.agendamentos('b1'),
          servicos: repo.servicos('b1'),
          inicio: inicioSemana,
          fim: inicioSemana.add(const Duration(days: 7)),
        );
    final antes = cargas().firstWhere((c) => c.barbeiro.id == 'bar2');
    expect(antes.barbeiro.comissaoPercentual, 50);
    expect(antes.comissao, antes.receita * 0.5);

    repo.salvarBarbeiro(antes.barbeiro.copyWith(comissaoPercentual: 40));
    final depois = cargas().firstWhere((c) => c.barbeiro.id == 'bar2');
    expect(depois.barbeiro.comissaoPercentual, 40);
    expect(depois.comissao, depois.receita * 0.4);
  });

  test('novo barbeiro nasce com a comissão escolhida, limitada a 0–100', () {
    final repo = RepositorioSeed();
    final novo = repo.adicionarBarbeiro('b1', 'Novo', comissaoPercentual: 35);
    expect(novo.comissaoPercentual, 35);
    final exagerado =
        repo.adicionarBarbeiro('b1', 'Exagerado', comissaoPercentual: 150);
    expect(exagerado.comissaoPercentual, 100);
  });

  testWidgets('ajustes em menu agrupado, uma página por item', (tester) async {
    _telaAlta(tester);
    await tester.pumpWidget(_appDono(RepositorioSeed()));
    await tester.pump();
    await tester.tap(find.text('Ajustes'));
    await tester.pumpAndSettle();

    // Menu: bate o olho e acha, agrupado.
    expect(find.text('MINHA BARBEARIA'), findsOneWidget);
    expect(find.text('Equipe e comissões'), findsOneWidget);
    expect(find.text('Serviços'), findsOneWidget);
    expect(find.text('Horários'), findsOneWidget);
    expect(find.text('Avaliações'), findsOneWidget);
    expect(find.text('Plano e dados'), findsOneWidget);
    expect(find.text('Endereço e cancelamento'), findsOneWidget);
    expect(find.text('Sair'), findsOneWidget);

    await tester.tap(find.text('Equipe e comissões'));
    await tester.pumpAndSettle();
    expect(find.text('Rafael Souza'), findsWidgets);
    expect(find.text('COMISSÕES'), findsOneWidget);
    expect(find.text('Adicionar serviço'), findsNothing);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Serviços'));
    await tester.pumpAndSettle();
    expect(find.text('Adicionar serviço'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Horários'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Barbearia hoje:'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Plano e dados'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Plano Rente'), findsWidgets);
    expect(find.text('Cancelar assinatura'), findsOneWidget);
  });

  testWidgets('comissões acumuladas alternam semana e mês', (tester) async {
    _telaAlta(tester);
    await tester.pumpWidget(_appDono(RepositorioSeed()));
    await tester.pump();
    await _abrirGestao(tester);

    expect(find.textContaining('Total R\$'), findsOneWidget);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Mês'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Total R\$'), findsOneWidget);
    // Percentual de cada barbeiro aparece na linha da comissão.
    expect(find.textContaining('50% ·'), findsWidgets);
  });

  testWidgets('editar barbeiro salva comissão e barra percentual inválido',
      (tester) async {
    _telaAlta(tester);
    final repo = RepositorioSeed();
    await tester.pumpWidget(_appDono(repo));
    await tester.pump();
    await _abrirGestao(tester);

    await tester.tap(find.text('Rafael Souza').first);
    await tester.pumpAndSettle();
    expect(find.text('Comissão (%)'), findsOneWidget);

    // Inválido: não salva e mostra o erro.
    await tester.enterText(
        find.widgetWithText(TextField, 'Comissão (%)'), '150');
    await tester.tap(find.text('Salvar barbeiro'));
    await tester.pumpAndSettle();
    expect(find.text('Comissão deve ser de 0 a 100%.'), findsOneWidget);
    expect(
      repo.barbeiros('b1').firstWhere((b) => b.id == 'bar2').comissaoPercentual,
      50,
    );

    // Válido: salva e a Equipe passa a mostrar o novo percentual.
    await tester.enterText(
        find.widgetWithText(TextField, 'Comissão (%)'), '40');
    await tester.tap(find.text('Salvar barbeiro'));
    await tester.pumpAndSettle();
    expect(
      repo.barbeiros('b1').firstWhere((b) => b.id == 'bar2').comissaoPercentual,
      40,
    );
    expect(find.textContaining('comissão 40%'), findsOneWidget);
  });
}
