import '../../../data/models.dart';

/// Usuário autenticado. Dono/barbeiro gerencia uma barbearia;
/// cliente (feature 19) tem conta opcional só para ver os próprios
/// agendamentos em qualquer aparelho — agendar sem conta, com
/// nome + WhatsApp, continua funcionando igual.
class Usuario {
  const Usuario({
    required this.id,
    required this.nome,
    required this.email,
    this.papel = Papel.dono,
    this.barbeariaId,
    this.telefone,
  });

  final String id;
  final String nome;
  final String email;
  final Papel papel;

  /// WhatsApp informado pelo cliente: liga à conta os
  /// agendamentos feitos sem conta ou lançados manualmente pelo
  /// dono com esse número, para o histórico (e a avaliação)
  /// aparecer em qualquer aparelho (feature 35).
  final String? telefone;

  /// Barbearia que o usuário gerencia (dono/barbeiro).
  /// Cliente não tem barbearia vinculada.
  final String? barbeariaId;

  bool get ehCliente => papel == Papel.cliente;

  /// Só quem tem barbearia vinculada (e não é cliente) gerencia.
  bool get ehDono => papel != Papel.cliente && barbeariaId != null;

  Usuario copyWith({
    String? nome,
    Papel? papel,
    String? barbeariaId,
    bool limparBarbearia = false,
    String? telefone,
  }) {
    return Usuario(
      id: id,
      nome: nome ?? this.nome,
      email: email,
      papel: papel ?? this.papel,
      barbeariaId: limparBarbearia ? null : (barbeariaId ?? this.barbeariaId),
      telefone: telefone ?? this.telefone,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'nome': nome,
        'email': email,
        'papel': papel.name,
        'barbeariaId': barbeariaId,
        'telefone': telefone,
        // Só dígitos: é o que as regras do Firestore comparam com
        // o WhatsApp do agendamento sem conta/manual (feature 35).
        'telefoneDigitos': telefone == null ? null : digitosTelefone(telefone!),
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
        telefone: json['telefone'] as String?,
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

  /// Conta demo de cliente (só no auth fake), oferecida no login
  /// do cliente. Null no auth real.
  ({String email, String senha})? get contaDemoCliente => null;

  Future<Usuario?> sessaoAtual();

  Future<Usuario> cadastrar({
    required String nome,
    required String email,
    required String senha,
    String? barbeariaId,
  });

  Future<Usuario> entrar({required String email, required String senha});

  Future<Usuario> entrarComGoogle();

  /// Envia o e-mail de redefinição de senha ("esqueci a senha").
  /// Não revela se a conta existe: e-mail sem conta também
  /// "funciona" do ponto de vista de quem pediu. O padrão é o
  /// comportamento do modo demo/fake — recuperação de verdade só
  /// com o Firebase conectado.
  Future<void> recuperarSenha({required String email}) async {
    throw const AuthException(
      'Recuperação de senha disponível só com o Firebase conectado.',
    );
  }

  /// Cadastro de cliente: conta sem barbearia, papel cliente.
  /// Implementações podem sobrescrever para já gravar o perfil
  /// como cliente; o padrão cadastra e ajusta o perfil.
  Future<Usuario> cadastrarCliente({
    required String nome,
    required String email,
    required String senha,
  }) async {
    final usuario = await cadastrar(nome: nome, email: email, senha: senha);
    return atualizarPerfil(
      usuario.copyWith(papel: Papel.cliente, limparBarbearia: true),
    );
  }

  /// Login com Google como cliente: conta nova nasce cliente;
  /// conta existente mantém o papel dela (dono continua dono).
  Future<Usuario> entrarComGoogleCliente() async {
    final usuario = await entrarComGoogle();
    if (usuario.barbeariaId == null && !usuario.ehCliente) {
      return atualizarPerfil(usuario.copyWith(papel: Papel.cliente));
    }
    return usuario;
  }

  /// Atualiza nome/papel/barbearia do perfil (ex.: vincular a
  /// barbearia recém-criada no cadastro do dono).
  Future<Usuario> atualizarPerfil(Usuario usuario);

  Future<void> sair();

  /// Apaga a conta de login (LGPD). Os dados do app devem ser
  /// excluídos/anonimizados antes, pelo repositório. Pode exigir
  /// login recente: nesse caso lança [AuthException] pedindo
  /// para entrar de novo e repetir.
  Future<void> excluirConta() async {
    throw const AuthException('Exclusão de conta indisponível neste modo.');
  }
}

/// Formato de e-mail aceito no cadastro e na recuperação de senha.
bool emailValido(String email) =>
    RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email.trim());

/// Validação pura do cadastro (testável sem UI nem rede).
/// Retorna a mensagem de erro ou null se estiver tudo certo.
String? validarCadastro({
  required String nome,
  required String email,
  required String senha,
}) {
  if (nome.trim().length < 2) return 'Informe seu nome.';
  if (!emailValido(email)) return 'Informe um e-mail válido.';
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
