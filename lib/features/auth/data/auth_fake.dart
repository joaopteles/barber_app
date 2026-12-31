import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../../data/models.dart';
import '../domain/auth_repository.dart';

/// Implementação FAKE de autenticação, enquanto as configs do
/// Firebase não chegam: contas e sessão ficam no aparelho
/// (shared_preferences), para o fluxo funcionar de ponta a ponta.
///
/// ATENÇÃO: isto NÃO é autenticação de verdade — senha em texto puro
/// local, só para demonstração. A troca pela implementação Firebase
/// está documentada em `AuthRepository` e docs/ambientes.md.
class AuthRepositoryFake extends AuthRepository {
  static const _chaveContas = 'rente_fake_contas';
  static const _chaveSessao = 'rente_fake_sessao';
  // Chaves do nome antigo (Navalha), lidas como fallback na migração.
  static const _chaveContasLegado = 'navalha_fake_contas';
  static const _chaveSessaoLegado = 'navalha_fake_sessao';

  /// Conta demo do dono da Dom Corte (barbearia seed). Só existe
  /// neste auth fake; com Firebase conectado ela não autentica e a
  /// tela de login nem oferece o card (ver [AuthRepository.contaDemo]).
  static const emailDemo = 'dono@domcorte.com.br';
  static const senhaDemo = 'rente123';

  /// Conta demo do cliente (feature 19): os agendamentos "Você
  /// (demo)" do seed estão vinculados a este uid.
  static const emailDemoCliente = 'cliente@demo.com.br';
  static const senhaDemoCliente = 'rente123';
  static const idDemoCliente = 'u-cliente-demo';

  @override
  ({String email, String senha})? get contaDemo =>
      (email: emailDemo, senha: senhaDemo);

  @override
  ({String email, String senha})? get contaDemoCliente =>
      (email: emailDemoCliente, senha: senhaDemoCliente);

  Future<Map<String, dynamic>> _contas() async {
    final prefs = await SharedPreferences.getInstance();
    final bruto =
        prefs.getString(_chaveContas) ?? prefs.getString(_chaveContasLegado);
    if (bruto == null) return {};
    return jsonDecode(bruto) as Map<String, dynamic>;
  }

  Future<void> _salvarSessao(Usuario usuario) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_chaveSessao, jsonEncode(usuario.toJson()));
  }

  @override
  Future<Usuario?> sessaoAtual() async {
    final prefs = await SharedPreferences.getInstance();
    final bruto =
        prefs.getString(_chaveSessao) ?? prefs.getString(_chaveSessaoLegado);
    if (bruto == null) return null;
    try {
      return Usuario.fromJson(jsonDecode(bruto) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<Usuario> cadastrar({
    required String nome,
    required String email,
    required String senha,
    String? barbeariaId,
  }) =>
      _cadastrar(
        nome: nome,
        email: email,
        senha: senha,
        barbeariaId: barbeariaId,
        papel: Papel.dono,
      );

  @override
  Future<Usuario> cadastrarCliente({
    required String nome,
    required String email,
    required String senha,
  }) =>
      _cadastrar(
        nome: nome,
        email: email,
        senha: senha,
        papel: Papel.cliente,
      );

  Future<Usuario> _cadastrar({
    required String nome,
    required String email,
    required String senha,
    String? barbeariaId,
    required Papel papel,
  }) async {
    final erro = validarCadastro(nome: nome, email: email, senha: senha);
    if (erro != null) throw AuthException(erro);
    final chave = email.trim().toLowerCase();
    final contas = await _contas();
    if (chave == emailDemo ||
        chave == emailDemoCliente ||
        contas.containsKey(chave)) {
      throw const AuthException(
        'Já existe uma conta com esse e-mail. Faça login.',
      );
    }
    final usuario = Usuario(
      id: 'u${DateTime.now().microsecondsSinceEpoch}',
      nome: nome.trim(),
      email: chave,
      papel: papel,
      barbeariaId: barbeariaId,
    );
    contas[chave] = {'senha': senha, 'usuario': usuario.toJson()};
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_chaveContas, jsonEncode(contas));
    await _salvarSessao(usuario);
    return usuario;
  }

  @override
  Future<Usuario> entrar({
    required String email,
    required String senha,
  }) async {
    final chave = email.trim().toLowerCase();
    if (chave == emailDemo && senha == senhaDemo) {
      const usuario = Usuario(
        id: 'u-demo',
        nome: 'Dom (dono)',
        email: emailDemo,
        barbeariaId: 'b1',
      );
      await _salvarSessao(usuario);
      return usuario;
    }
    if (chave == emailDemoCliente && senha == senhaDemoCliente) {
      const usuario = Usuario(
        id: idDemoCliente,
        nome: 'Você (demo)',
        email: emailDemoCliente,
        papel: Papel.cliente,
      );
      await _salvarSessao(usuario);
      return usuario;
    }
    final contas = await _contas();
    final conta = contas[chave] as Map<String, dynamic>?;
    if (conta == null || conta['senha'] != senha) {
      throw const AuthException('E-mail ou senha incorretos.');
    }
    final usuario = Usuario.fromJson(conta['usuario'] as Map<String, dynamic>);
    await _salvarSessao(usuario);
    return usuario;
  }

  @override
  Future<Usuario> entrarComGoogle() async {
    throw const AuthException(
      'Login com Google disponível só com o Firebase conectado.',
    );
  }

  @override
  Future<Usuario> atualizarPerfil(Usuario usuario) async {
    // Persiste também na conta guardada: sem isso, sair e entrar
    // de novo perdia o vínculo com a barbearia / o papel.
    final contas = await _contas();
    final chave = usuario.email.trim().toLowerCase();
    final conta = contas[chave] as Map<String, dynamic>?;
    if (conta != null) {
      conta['usuario'] = usuario.toJson();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_chaveContas, jsonEncode(contas));
    }
    await _salvarSessao(usuario);
    return usuario;
  }

  @override
  Future<void> sair() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_chaveSessao);
    await prefs.remove(_chaveSessaoLegado);
  }

  @override
  Future<void> excluirConta() async {
    final usuario = await sessaoAtual();
    if (usuario == null) throw const AuthException('Você não está logado.');
    final contas = await _contas();
    contas.remove(usuario.email.trim().toLowerCase());
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_chaveContas, jsonEncode(contas));
    await sair();
  }
}
