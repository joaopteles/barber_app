import 'package:flutter_test/flutter_test.dart';
import 'package:navalha/data/repositorio.dart';
import 'package:navalha/features/auth/data/auth_fake.dart';
import 'package:navalha/features/auth/domain/auth_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('validarCadastro', () {
    test('aceita cadastro válido', () {
      expect(
        validarCadastro(
          nome: 'João',
          email: 'joao@exemplo.com',
          senha: '123456',
        ),
        isNull,
      );
    });

    test('rejeita e-mail inválido e senha curta', () {
      expect(
        validarCadastro(nome: 'João', email: 'joao', senha: '123456'),
        isNotNull,
      );
      expect(
        validarCadastro(
          nome: 'João',
          email: 'joao@exemplo.com',
          senha: '123',
        ),
        isNotNull,
      );
    });
  });

  group('identificação do cliente', () {
    test('máscara de telefone BR', () {
      expect(mascararTelefone('31999998888'), '(31) 99999-8888');
      expect(mascararTelefone('3133334444'), '(31) 3333-4444');
    });

    test('valida nome e WhatsApp com DDD', () {
      expect(
        validarIdentificacao(nome: 'Ana', telefone: '(31) 99999-8888'),
        isNull,
      );
      expect(
        validarIdentificacao(nome: 'Ana', telefone: '99999'),
        isNotNull,
      );
    });
  });

  group('AuthRepositoryFake', () {
    test('cadastro persiste sessão e login funciona', () async {
      final auth = AuthRepositoryFake();
      final usuario = await auth.cadastrar(
        nome: 'Maria',
        email: 'maria@exemplo.com',
        senha: 'segredo',
        barbeariaId: 'b9',
      );
      expect(usuario.barbeariaId, 'b9');
      expect((await auth.sessaoAtual())?.email, 'maria@exemplo.com');

      await auth.sair();
      expect(await auth.sessaoAtual(), isNull);

      final logada = await auth.entrar(
        email: 'maria@exemplo.com',
        senha: 'segredo',
      );
      expect(logada.nome, 'Maria');
    });

    test('senha errada e e-mail duplicado são rejeitados', () async {
      final auth = AuthRepositoryFake();
      await auth.cadastrar(
        nome: 'Maria',
        email: 'maria@exemplo.com',
        senha: 'segredo',
      );
      expect(
        () => auth.entrar(email: 'maria@exemplo.com', senha: 'errada'),
        throwsA(isA<AuthException>()),
      );
      expect(
        () => auth.cadastrar(
          nome: 'Outra',
          email: 'maria@exemplo.com',
          senha: 'segredo',
        ),
        throwsA(isA<AuthException>()),
      );
    });

    test('conta demo do dono entra', () async {
      final auth = AuthRepositoryFake();
      final dono = await auth.entrar(
        email: AuthRepositoryFake.emailDemo,
        senha: AuthRepositoryFake.senhaDemo,
      );
      expect(dono.barbeariaId, 'b1');
    });
  });

  group('criarBarbearia', () {
    test('cria barbearia com slug, dono e serviços padrão', () {
      final repo = RepositorioSeed();
      final b = repo.criarBarbearia(
        nomeBarbearia: 'Barbearia do João',
        nomeDono: 'João',
      );
      expect(b.slug, 'barbeariadojoao');
      expect(repo.barbeariaPorSlug('barbeariadojoao')?.id, b.id);
      expect(repo.barbeiros(b.id), hasLength(1));
      expect(repo.servicos(b.id), hasLength(3));
    });
  });
}
