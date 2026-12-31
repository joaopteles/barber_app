import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:rente/app_state.dart';
import 'package:rente/core/design_system/tokens.dart';
import 'package:rente/data/repositorio.dart';
import 'package:rente/features/auth/data/auth_fake.dart';
import 'package:rente/features/gestao/presentation/gestao_page.dart';
import 'package:rente/features/horarios/domain/intervalos.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _appDono(RepositorioSeed repo) {
  final cubit = AppCubit(repo, AuthRepositoryFake());
  cubit.entrar(AuthRepositoryFake.emailDemo, AuthRepositoryFake.senhaDemo);
  return BlocProvider.value(
    value: cubit,
    child: MaterialApp(theme: renteTheme(), home: const GestaoPage()),
  );
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('jornada fora do funcionamento é detectada', () {
    const funcionamento = {
      1: [(9 * 60, 12 * 60), (13 * 60, 19 * 60)],
    };
    // Dentro dos dois intervalos: ok.
    expect(
      jornadaForaDoFuncionamento(
        {
          1: [(9 * 60, 12 * 60)]
        },
        funcionamento,
      ),
      isFalse,
    );
    // Começa antes de abrir e atravessa o almoço: fora.
    expect(
      jornadaForaDoFuncionamento(
        {
          1: [(8 * 60, 14 * 60)]
        },
        funcionamento,
      ),
      isTrue,
    );
    // Dia em que a barbearia fecha: fora.
    expect(
      jornadaForaDoFuncionamento(
        {
          7: [(9 * 60, 12 * 60)]
        },
        funcionamento,
      ),
      isTrue,
    );
  });

  testWidgets('gestão separa horários da barbearia dos horários do barbeiro',
      (tester) async {
    tester.view.physicalSize = const Size(900, 3200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repo = RepositorioSeed();
    // Rafael atende também no domingo, quando a barbearia fecha.
    final rafael = repo.barbeiros('b1').firstWhere((b) => b.id == 'bar2');
    repo.salvarBarbeiro(rafael.copyWith(jornada: {
      ...rafael.jornada,
      7: [(9 * 60, 12 * 60)],
    }));

    await tester.pumpWidget(_appDono(repo));
    await tester.pump();
    await tester.tap(find.text('Ajustes'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Equipe e comissões'));
    await tester.pumpAndSettle();

    // Equipe: resumo de hoje por barbeiro e aviso fora do horário.
    expect(find.textContaining('Hoje:'), findsWidgets);
    expect(
      find.textContaining('Fora do horário da barbearia'),
      findsOneWidget,
    );

    // Atalho de relógio abre direto nos horários dele.
    await tester.tap(find.byTooltip('Horários de Rafael Souza'));
    await tester.pumpAndSettle();
    expect(find.text('Horários de Rafael Souza'), findsOneWidget);
    expect(find.textContaining('Quando ele atende'), findsOneWidget);
    // Sem ExpansionTile: horários já vêm abertos (feature 35).
    expect(find.byType(ExpansionTile), findsNothing);
    expect(
      find.textContaining('fora do horário da barbearia'),
      findsOneWidget,
    );
    await tester.tap(find.text('Voltar'));
    await tester.pumpAndSettle();

    // Página de horários diz que é quando ela abre.
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Horários'));
    await tester.pumpAndSettle();
    expect(find.text('HORÁRIOS DA BARBEARIA'), findsWidgets);
    expect(find.textContaining('Barbearia hoje:'), findsOneWidget);
    expect(
      find.textContaining('Quando a barbearia abre'),
      findsOneWidget,
    );
    expect(
      find.textContaining('horários de cada barbeiro ficam na Equipe'),
      findsOneWidget,
    );
    // Aba própria não precisa de ExpansionTile: conteúdo direto.
    expect(find.byType(ExpansionTile), findsNothing);
  });
}
