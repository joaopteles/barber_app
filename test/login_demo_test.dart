import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:rente/app_state.dart';
import 'package:rente/core/design_system/tokens.dart';
import 'package:rente/data/repositorio.dart';
import 'package:rente/features/auth/data/auth_fake.dart';
import 'package:rente/features/auth/domain/auth_repository.dart';
import 'package:rente/features/auth/presentation/login_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Auth "real" mínimo: herda o contrato sem conta demo, como o
/// AuthRepositoryFirebase (que não pode ser instanciado sem o
/// Firebase inicializado).
class _AuthRealFake extends AuthRepository {
  @override
  Future<Usuario?> sessaoAtual() async => null;

  @override
  Future<Usuario> cadastrar({
    required String nome,
    required String email,
    required String senha,
    String? barbeariaId,
  }) =>
      throw UnimplementedError();

  @override
  Future<Usuario> entrar({required String email, required String senha}) =>
      throw const AuthException('E-mail ou senha incorretos.');

  @override
  Future<Usuario> entrarComGoogle() => throw UnimplementedError();

  @override
  Future<Usuario> atualizarPerfil(Usuario usuario) async => usuario;

  @override
  Future<void> sair() async {}
}

Widget _app(AppCubit cubit) {
  return BlocProvider.value(
    value: cubit,
    child: MaterialApp(theme: renteTheme(), home: const LoginPage()),
  );
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('com auth fake o card demo aparece e o login demo funciona',
      (tester) async {
    tester.view.physicalSize = const Size(900, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final cubit = AppCubit(RepositorioSeed(), AuthRepositoryFake());
    await tester.pumpWidget(_app(cubit));
    await tester.pump();

    expect(find.text('Conta demo'), findsOneWidget);
    expect(
      find.textContaining(AuthRepositoryFake.emailDemo),
      findsOneWidget,
    );

    await tester.tap(find.text('Usar'));
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Entrar'));
    await tester.pumpAndSettle();

    expect(find.textContaining('incorret'), findsNothing);
    expect(cubit.state.usuario?.email, AuthRepositoryFake.emailDemo);
  });

  testWidgets('com auth real (sem demo) o card demo não aparece',
      (tester) async {
    tester.view.physicalSize = const Size(900, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final cubit = AppCubit(RepositorioSeed(), _AuthRealFake());
    await tester.pumpWidget(_app(cubit));
    await tester.pump();

    expect(find.text('Conta demo'), findsNothing);
    expect(find.text('Usar'), findsNothing);
    expect(find.textContaining(AuthRepositoryFake.emailDemo), findsNothing);
    expect(find.textContaining(AuthRepositoryFake.senhaDemo), findsNothing);
    // Login normal continua disponível.
    expect(find.widgetWithText(FilledButton, 'Entrar'), findsOneWidget);
  });
}
