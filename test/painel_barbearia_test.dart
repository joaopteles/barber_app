import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:rente/app_state.dart';
import 'package:rente/core/design_system/tokens.dart';
import 'package:rente/data/repositorio.dart';
import 'package:rente/features/auth/domain/auth_repository.dart';
import 'package:rente/features/barbearias/presentation/barbearia_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Auth mínimo com sessão pré-definida (null = visitante).
class _AuthSessao extends AuthRepository {
  _AuthSessao(this.usuario);

  final Usuario? usuario;

  @override
  Future<Usuario?> sessaoAtual() async => usuario;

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
      throw UnimplementedError();

  @override
  Future<Usuario> entrarComGoogle() => throw UnimplementedError();

  @override
  Future<Usuario> atualizarPerfil(Usuario usuario) async => usuario;

  @override
  Future<void> sair() async {}
}

Widget _app(Usuario? usuario) {
  final cubit = AppCubit(RepositorioSeed(), _AuthSessao(usuario));
  return BlocProvider.value(
    value: cubit,
    child: MaterialApp(
      theme: renteTheme(),
      home: const BarbeariaPage(slug: 'domcorte'),
    ),
  );
}

Future<void> _ateOFim(WidgetTester tester) async {
  await tester.pump();
  await tester.pump();
  await tester.scrollUntilVisible(
    find.text('Agendar horário'),
    200,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pump();
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  void telaAlta(WidgetTester tester) {
    tester.view.physicalSize = const Size(900, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  testWidgets('visitante não vê o botão Painel da barbearia',
      (tester) async {
    telaAlta(tester);
    await tester.pumpWidget(_app(null));
    await _ateOFim(tester);

    expect(find.text('Agendar horário'), findsOneWidget);
    expect(find.text('Painel da barbearia'), findsNothing);
  });

  testWidgets('dono da barbearia vê o botão Painel da barbearia',
      (tester) async {
    telaAlta(tester);
    await tester.pumpWidget(_app(const Usuario(
      id: 'u-dono',
      nome: 'Dom',
      email: 'dono@domcorte.com.br',
      barbeariaId: 'b1',
    )));
    await _ateOFim(tester);

    expect(find.text('Painel da barbearia'), findsOneWidget);
  });

  testWidgets('dono de outra barbearia não vê o botão', (tester) async {
    telaAlta(tester);
    await tester.pumpWidget(_app(const Usuario(
      id: 'u-outro',
      nome: 'Outro',
      email: 'outro@studioouro.com.br',
      barbeariaId: 'b2',
    )));
    await _ateOFim(tester);

    expect(find.text('Agendar horário'), findsOneWidget);
    expect(find.text('Painel da barbearia'), findsNothing);
  });
}
