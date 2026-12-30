import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:rente/app_state.dart';
import 'package:rente/core/design_system/tokens.dart';
import 'package:rente/data/repositorio.dart';
import 'package:rente/features/agendamento/presentation/meus_agendamentos_page.dart';
import 'package:rente/features/auth/data/auth_fake.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _app(AppCubit cubit) {
  return BlocProvider.value(
    value: cubit,
    child: MaterialApp(
      theme: renteTheme(),
      home: const MeusAgendamentosPage(),
    ),
  );
}

void _telaAlta(WidgetTester tester) {
  tester.view.physicalSize = const Size(900, 3000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

double _y(WidgetTester tester, Finder finder) => tester.getTopLeft(finder).dy;

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('próximo em destaque, futuros agrupados e anteriores separados',
      (tester) async {
    _telaAlta(tester);
    final repo = RepositorioSeed();
    final hoje = DateTime.now();
    DateTime em(int dias, int hora, [int minuto = 0]) =>
        DateTime(hoje.year, hoje.month, hoje.day + dias, hora, minuto);

    // Seed já tem: amanhã 14:00 (ag2) e passado há 2 dias (ag0),
    // ambos do cliente demo.
    // Amanhã 09:00 vira o próximo (antes do das 14:00).
    repo.criarAgendamento(
      barbeariaId: 'b1',
      barbeiroId: 'bar1',
      servicoId: 's1',
      clienteNome: 'Você (demo)',
      inicio: em(1, 9),
      duracaoMinutos: 30,
    );
    // Daqui a 3 dias: grupo "Esta semana".
    repo.criarAgendamento(
      barbeariaId: 'b1',
      barbeiroId: 'bar2',
      servicoId: 's2',
      clienteNome: 'Você (demo)',
      inicio: em(3, 10, 30),
      duracaoMinutos: 20,
    );
    // Daqui a 10 dias: grupo pela data.
    repo.criarAgendamento(
      barbeariaId: 'b1',
      barbeiroId: 'bar1',
      servicoId: 's1',
      clienteNome: 'Você (demo)',
      inicio: em(10, 11),
      duracaoMinutos: 30,
    );
    // Cancelado futuro não entra no caminho do próximo.
    final cancelado = repo.criarAgendamento(
      barbeariaId: 'b1',
      barbeiroId: 'bar1',
      servicoId: 's1',
      clienteNome: 'Você (demo)',
      inicio: em(2, 16),
      duracaoMinutos: 30,
    );
    repo.cancelarAgendamento(cancelado.id);

    final cubit = AppCubit(repo, AuthRepositoryFake());
    await tester.pumpWidget(_app(cubit));
    await tester.pump();

    // Destaque do próximo: selo, horário e data relativa.
    final proximo = find.byKey(const ValueKey('proximo-agendamento'));
    expect(proximo, findsOneWidget);
    expect(
      find.descendant(of: proximo, matching: find.text('PRÓXIMO')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: proximo, matching: find.text('09:00')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: proximo,
        matching: find.textContaining('Amanhã'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(of: proximo, matching: find.text('Remarcar')),
      findsOneWidget,
    );

    // Ordem cronológica dos demais futuros, agrupados por data.
    expect(find.text('Amanhã'), findsOneWidget); // cabeçalho do grupo
    expect(find.text('Esta semana'), findsOneWidget);
    expect(_y(tester, find.text('14:00')),
        lessThan(_y(tester, find.text('Esta semana'))));
    expect(_y(tester, find.text('10:30')),
        lessThan(_y(tester, find.text('11:00'))));

    // Passado na seção Anteriores, com Avaliar, depois dos futuros.
    expect(find.text('Anteriores'), findsOneWidget);
    expect(find.text('Avaliar'), findsOneWidget);
    expect(_y(tester, find.text('11:00')),
        lessThan(_y(tester, find.text('Anteriores'))));
    expect(_y(tester, find.text('Anteriores')),
        lessThan(_y(tester, find.text('Avaliar'))));

    // Cancelado separado no fim e rotulado.
    expect(find.text('Cancelados'), findsOneWidget);
    expect(find.text('Cancelado'), findsOneWidget);
    expect(_y(tester, find.text('Anteriores')),
        lessThan(_y(tester, find.text('Cancelados'))));
    expect(_y(tester, find.text('Cancelados')),
        lessThan(_y(tester, find.text('16:00'))));
  });

  testWidgets('sem agendamentos mostra estado vazio', (tester) async {
    _telaAlta(tester);
    final cubit = AppCubit(RepositorioSeed(), AuthRepositoryFake());
    // Conta de cliente nova: nenhum agendamento vinculado.
    await cubit.cadastrarCliente(
      nome: 'Ana',
      email: 'ana@exemplo.com',
      senha: 'segredo',
    );
    await tester.pumpWidget(_app(cubit));
    await tester.pump();
    await tester.pump();

    expect(find.text('Nenhum agendamento ainda'), findsOneWidget);
    expect(find.text('PRÓXIMO'), findsNothing);
    expect(find.text('Anteriores'), findsNothing);
  });
}
