import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:flutter/foundation.dart';

import '../../../data/models.dart';
import '../domain/auth_repository.dart';

/// Autenticação real com Firebase Auth (e-mail/senha e Google).
/// O perfil (nome, papel, barbeariaId) fica em `users/{uid}` no
/// Firestore; se as regras ainda não foram publicadas e a leitura/
/// escrita do perfil falhar, o login continua funcionando com os
/// dados básicos da conta.
class AuthRepositoryFirebase extends AuthRepository {
  AuthRepositoryFirebase({fb.FirebaseAuth? auth, FirebaseFirestore? db})
      : _auth = auth ?? fb.FirebaseAuth.instance,
        _db = db ?? FirebaseFirestore.instance;

  final fb.FirebaseAuth _auth;
  final FirebaseFirestore _db;

  /// Auth real não tem conta demo: a tela de login não oferece o
  /// card (a credencial demo só existe no auth fake).
  @override
  ({String email, String senha})? get contaDemo => null;

  Future<Usuario> _perfil(fb.User user,
      {String? nome, String? barbeariaId, Papel papelNovo = Papel.dono}) async {
    var usuario = Usuario(
      id: user.uid,
      nome: nome ?? user.displayName ?? user.email?.split('@').first ?? '',
      email: user.email ?? '',
      papel: papelNovo,
      barbeariaId: barbeariaId,
    );
    try {
      final doc = await _db.collection('users').doc(user.uid).get();
      if (doc.exists) {
        final dados = doc.data() ?? {};
        usuario = Usuario(
          id: user.uid,
          nome: (dados['nome'] as String?) ?? usuario.nome,
          email: usuario.email,
          papel: Papel.values.firstWhere(
            (p) => p.name == dados['papel'],
            orElse: () => Papel.dono,
          ),
          barbeariaId: (dados['barbeariaId'] as String?) ?? barbeariaId,
          telefone: dados['telefone'] as String?,
        );
      } else {
        await _db.collection('users').doc(user.uid).set(usuario.toJson());
      }
    } catch (_) {
      // Regras do Firestore ainda não publicadas: segue sem perfil
      // remoto; o cadastro/login em si já funcionou.
    }
    return usuario;
  }

  AuthException _traduzir(fb.FirebaseAuthException e) {
    return AuthException(switch (e.code) {
      'email-already-in-use' =>
        'Já existe uma conta com esse e-mail. Faça login.',
      'invalid-email' => 'Informe um e-mail válido.',
      'weak-password' => 'A senha precisa de pelo menos 6 caracteres.',
      'user-not-found' ||
      'wrong-password' ||
      'invalid-credential' =>
        'E-mail ou senha incorretos.',
      'user-disabled' => 'Esta conta foi desativada.',
      'operation-not-allowed' =>
        'Login por e-mail/senha ainda não ativado no Firebase.',
      'popup-closed-by-user' => 'Login com Google cancelado.',
      'network-request-failed' =>
        'Sem conexão com o Firebase. Verifique a internet.',
      _ => 'Erro de autenticação (${e.code}). Tente de novo.',
    });
  }

  @override
  Future<Usuario?> sessaoAtual() async {
    final user = _auth.currentUser;
    if (user == null) return null;
    return await _perfil(user);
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
    try {
      final cred = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: senha,
      );
      await cred.user?.updateDisplayName(nome.trim());
      return await _perfil(cred.user!,
          nome: nome.trim(), barbeariaId: barbeariaId, papelNovo: papel);
    } on fb.FirebaseAuthException catch (e) {
      throw _traduzir(e);
    }
  }

  @override
  Future<Usuario> entrar({
    required String email,
    required String senha,
  }) async {
    try {
      final cred = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: senha,
      );
      return await _perfil(cred.user!);
    } on fb.FirebaseAuthException catch (e) {
      throw _traduzir(e);
    }
  }

  @override
  Future<void> recuperarSenha({required String email}) async {
    if (!emailValido(email)) {
      throw const AuthException('Informe um e-mail válido.');
    }
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } on fb.FirebaseAuthException catch (e) {
      // Não revela se a conta existe: e-mail sem conta recebe a
      // mesma confirmação de quem tem conta.
      if (e.code == 'user-not-found') return;
      if (e.code == 'too-many-requests') {
        throw const AuthException(
          'Muitas tentativas. Aguarde um pouco e tente de novo.',
        );
      }
      throw _traduzir(e);
    }
  }

  @override
  Future<Usuario> entrarComGoogle() => _entrarComGoogle(Papel.dono);

  @override
  Future<Usuario> entrarComGoogleCliente() => _entrarComGoogle(Papel.cliente);

  /// Conta nova nasce com [papelNovo]; conta existente mantém o
  /// papel e o vínculo que já tem no perfil.
  Future<Usuario> _entrarComGoogle(Papel papelNovo) async {
    try {
      final provider = fb.GoogleAuthProvider();
      final cred = kIsWeb
          ? await _auth.signInWithPopup(provider)
          : await _auth.signInWithProvider(provider);
      return await _perfil(cred.user!, papelNovo: papelNovo);
    } on fb.FirebaseAuthException catch (e) {
      throw _traduzir(e);
    }
  }

  @override
  Future<Usuario> atualizarPerfil(Usuario usuario) async {
    try {
      await _db
          .collection('users')
          .doc(usuario.id)
          .set(usuario.toJson(), SetOptions(merge: true));
    } catch (_) {
      // Sem regras publicadas, o vínculo fica só nesta sessão.
    }
    return usuario;
  }

  @override
  Future<void> sair() => _auth.signOut();

  @override
  Future<void> excluirConta() async {
    final user = _auth.currentUser;
    if (user == null) throw const AuthException('Você não está logado.');
    try {
      await user.delete();
    } on fb.FirebaseAuthException catch (e) {
      if (e.code == 'requires-recent-login') {
        throw const AuthException(
          'Por segurança, saia, entre de novo e repita a exclusão.',
        );
      }
      throw _traduzir(e);
    }
  }
}
