import '../../../data/models.dart';

/// Usuário autenticado (dono/barbeiro). Cliente final não precisa de
/// conta para agendar: identifica-se com nome + WhatsApp no fluxo.
class Usuario {
  const Usuario({
    required this.id,
    required this.nome,
    required this.email,
    this.papel = Papel.dono,
    this.barbeariaId,
  });

  final String id;
  final String nome;
  final String email;
  final Papel papel;

  /// Barbearia que o usuário gerencia (dono/barbeiro).
  final String? barbeariaId;

  Usuario copyWith({String? nome, Papel? papel, String? barbeariaId}) {
    return Usuario(
      id: id,
      nome: nome ?? this.nome,
      email: email,
      papel: papel ?? this.papel,
      barbeariaId: barbeariaId ?? this.barbeariaId,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'nome': nome,
        'email': email,
        'papel': papel.name,
        'barbeariaId': barbeariaId,
      };

  factory Usuario.fromJson(Map<String, dynamic> json) => Usuario(
        id: json['id'] as String? ?? '',
        nome: json['nome'] as String? ?? '',
        email: json['email'] as String? ?? '',
        papel: Papel.values.firstWhere(
          (p) => p.name == json['papel'],
          orElse: () => Papel.dono,
        ),
        barbeariaId: json['barbeariaId'] as String?,
      );
}

/// Erro de autenticação com mensagem pronta para mostrar ao usuário.
class AuthException implements Exception {
  const AuthException(this.mensagem);
  final String mensagem;
  @override
  String toString() => mensagem;
}

/// Contrato de autenticação.
///
/// Implementação real: `AuthRepositoryFirebase` (firebase_auth).
/// `AuthRepositoryFake` é só fallback se a inicialização falhar.
abstract class AuthRepository {
  /// Credencial de demonstração oferecida na tela de login, ou null
  /// quando não há demo (auth real): a tela só mostra o card "Conta
  /// demo" se a implementação ativa souber autenticar essa conta.
  ({String email, String senha})? get contaDemo => null;

  Future<Usuario?> sessaoAtual();

  Future<Usuario> cadastrar({
    required String nome,
    required String email,
    required String senha,
    String? barbeariaId,
  });

  Future<Usuario> entrar({required String email, required String senha});

  Future<Usuario> entrarComGoogle();

  /// Atualiza nome/papel/barbearia do perfil (ex.: vincular a
  /// barbearia recém-criada no cadastro do dono).
  Future<Usuario> atualizarPerfil(Usuario usuario);

  Future<void> sair();
}

/// Validação pura do cadastro (testável sem UI nem rede).
/// Retorna a mensagem de erro ou null se estiver tudo certo.
String? validarCadastro({
  required String nome,
  required String email,
  required String senha,
}) {
  if (nome.trim().length < 2) return 'Informe seu nome.';
  final emailOk = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email.trim());
  if (!emailOk) return 'Informe um e-mail válido.';
  if (senha.length < 6) return 'A senha precisa de pelo menos 6 caracteres.';
  return null;
}

/// Validação pura da identificação do cliente no agendamento.
String? validarIdentificacao({
  required String nome,
  required String telefone,
}) {
  if (nome.trim().length < 2) return 'Informe seu nome.';
  final digitos = telefone.replaceAll(RegExp(r'\D'), '');
  if (digitos.length < 10 || digitos.length > 11) {
    return 'Informe um WhatsApp válido com DDD.';
  }
  return null;
}

/// Máscara simples de telefone BR: (31) 99999-9999.
String mascararTelefone(String entrada) {
  final d = entrada.replaceAll(RegExp(r'\D'), '');
  final digitos = d.length > 11 ? d.substring(0, 11) : d;
  if (digitos.length <= 2) return digitos.isEmpty ? '' : '($digitos';
  if (digitos.length <= 6) {
    return '(${digitos.substring(0, 2)}) ${digitos.substring(2)}';
  }
  if (digitos.length <= 10) {
    return '(${digitos.substring(0, 2)}) ${digitos.substring(2, 6)}-'
        '${digitos.substring(6)}';
  }
  return '(${digitos.substring(0, 2)}) ${digitos.substring(2, 7)}-'
      '${digitos.substring(7)}';
}
