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

/// Auth "real" mínimo (como o Firebase, sem conta demo) que só
/// registra o pedido de recuperação de senha.
class _AuthRecuperacao extends AuthRepository {
  String? emailRecuperacao;

  @override
  Future<void> recuperarSenha({required String email}) async {
    emailRecuperacao = email;
  }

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

Widget _app(AppCubit cubit, {bool comoCliente = false}) {
  return BlocProvider.value(
    value: cubit,
    child: MaterialApp(
      theme: renteTheme(),
      home: LoginPage(comoCliente: comoCliente),
    ),
  );
}

void _telaGrande(WidgetTester tester) {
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

  testWidgets('olho alterna mostrar/ocultar a senha no login e no cadastro',
      (tester) async {
    _telaGrande(tester);
    final cubit = AppCubit(RepositorioSeed(), _AuthRecuperacao());
    await tester.pumpWidget(_app(cubit));
    await tester.pump();

    // Login: e-mail é o campo 0, senha é o campo 1. Padrão oculto.
    TextField campoSenha() =>
        tester.widget<TextField>(find.byType(TextField).at(1));
    expect(campoSenha().obscureText, isTrue);

    await tester.tap(find.byIcon(Icons.visibility));
    await tester.pump();
    expect(campoSenha().obscureText, isFalse);
    expect(find.byIcon(Icons.visibility_off), findsOneWidget);

    await tester.tap(find.byIcon(Icons.visibility_off));
    await tester.pump();
    expect(campoSenha().obscureText, isTrue);

    // Cadastro: o mesmo campo de senha continua com o olho, e o
    // link de recuperação some (só faz sentido no login).
    await tester.tap(find.widgetWithText(TextButton, 'Criar conta'));
    await tester.pump();
    expect(find.text('Esqueci a senha'), findsNothing);
    expect(find.byIcon(Icons.visibility), findsOneWidget);
    await tester.tap(find.byIcon(Icons.visibility));
    await tester.pump();
    expect(find.byIcon(Icons.visibility_off), findsOneWidget);
  });

  testWidgets('esqueci a senha pede o e-mail, chama o repositório e confirma',
      (tester) async {
    _telaGrande(tester);
    final auth = _AuthRecuperacao();
    final cubit = AppCubit(RepositorioSeed(), auth);
    await tester.pumpWidget(_app(cubit, comoCliente: true));
    await tester.pump();

    await tester.tap(find.text('Esqueci a senha'));
    await tester.pumpAndSettle();
    expect(find.text('Recuperar senha'), findsOneWidget);

    await tester.enterText(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      ),
      'cliente@exemplo.com',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Enviar'));
    await tester.pumpAndSettle();

    expect(auth.emailRecuperacao, 'cliente@exemplo.com');
    // Confirmação não revela se a conta existe.
    expect(
      find.text(
        'Se houver conta com esse e-mail, enviamos o link de redefinição.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('esqueci a senha com e-mail inválido não chama o repositório',
      (tester) async {
    _telaGrande(tester);
    final auth = _AuthRecuperacao();
    final cubit = AppCubit(RepositorioSeed(), auth);
    await tester.pumpWidget(_app(cubit));
    await tester.pump();

    await tester.tap(find.text('Esqueci a senha'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      ),
      'nao-e-email',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Enviar'));
    await tester.pumpAndSettle();

    expect(auth.emailRecuperacao, isNull);
    expect(find.text('Informe um e-mail válido.'), findsOneWidget);
  });

  testWidgets('no modo demo a recuperação avisa que só com Firebase',
      (tester) async {
    _telaGrande(tester);
    final cubit = AppCubit(RepositorioSeed(), AuthRepositoryFake());
    await tester.pumpWidget(_app(cubit));
    await tester.pump();

    await tester.tap(find.text('Esqueci a senha'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      ),
      'dono@exemplo.com',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Enviar'));
    await tester.pumpAndSettle();

    expect(
      find.text('Recuperação de senha disponível só com o Firebase conectado.'),
      findsOneWidget,
    );
  });
}
