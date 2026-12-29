import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data/models.dart';
import 'data/repositorio.dart';
import 'features/auth/domain/auth_repository.dart';

/// Estado global do app.
///
/// Autenticação passa por [AuthRepository]: hoje fake com sessão
/// persistida localmente; com as configs do Firebase, troca-se a
/// implementação em main.dart sem tocar nas telas.
class AppState {
  const AppState({
    required this.barbearias,
    required this.versao,
    this.usuario,
    this.clienteNome,
    this.clienteTelefone,
    this.aviso,
  });

  final List<Barbearia> barbearias;

  /// Incrementa a cada mutação para reconstruir as telas.
  final int versao;

  /// Dono/barbeiro autenticado (null = visitante).
  final Usuario? usuario;

  /// Identificação leve do cliente (nome + WhatsApp do último
  /// agendamento), para "Meus agendamentos" sem cadastro pesado.
  final String? clienteNome;
  final String? clienteTelefone;

  /// Aviso de infraestrutura (ex.: Firestore sem regras publicadas,
  /// rodando em modo demo). Null = tudo conectado.
  final String? aviso;

  bool get logado => usuario != null;
  String? get usuarioNome => usuario?.nome;
}

class AppCubit extends Cubit<AppState> {
  AppCubit(this.repo, this.auth, {String? aviso})
      : super(
            AppState(barbearias: repo.barbearias(), versao: 0, aviso: aviso)) {
    _restaurar();
  }

  final Repositorio repo;
  final AuthRepository auth;

  static const _chaveClienteNome = 'rente_cliente_nome';
  static const _chaveClienteTelefone = 'rente_cliente_telefone';
  // Chaves do nome antigo (Navalha), lidas como fallback na migração.
  static const _chaveClienteNomeLegado = 'navalha_cliente_nome';
  static const _chaveClienteTelefoneLegado = 'navalha_cliente_telefone';

  Future<void> _restaurar() async {
    final usuario = await auth.sessaoAtual();
    final prefs = await SharedPreferences.getInstance();
    if (isClosed) return;
    emit(AppState(
      barbearias: repo.barbearias(),
      versao: state.versao + 1,
      usuario: usuario,
      clienteNome: prefs.getString(_chaveClienteNome) ?? prefs.getString(_chaveClienteNomeLegado),
      clienteTelefone: prefs.getString(_chaveClienteTelefone) ?? prefs.getString(_chaveClienteTelefoneLegado),
      aviso: state.aviso,
    ));
  }

  void _emitir({
    Usuario? usuario,
    bool limparUsuario = false,
    String? clienteNome,
    String? clienteTelefone,
  }) {
    if (isClosed) return;
    emit(AppState(
      barbearias: repo.barbearias(),
      versao: state.versao + 1,
      usuario: limparUsuario ? null : (usuario ?? state.usuario),
      clienteNome: clienteNome ?? state.clienteNome,
      clienteTelefone: clienteTelefone ?? state.clienteTelefone,
      aviso: state.aviso,
    ));
  }

  void recarregar() => _emitir();

  Future<Usuario> entrar(String email, String senha) async {
    final usuario = await auth.entrar(email: email, senha: senha);
    _emitir(usuario: usuario);
    return usuario;
  }

  /// Cadastro do dono: cria a conta e a barbearia dele de uma vez,
  /// já com serviços padrão e link próprio.
  Future<Usuario> cadastrarDono({
    required String nome,
    required String email,
    required String senha,
    required String nomeBarbearia,
  }) async {
    // Conta primeiro (regras do Firestore exigem autenticação para
    // criar a barbearia), depois a barbearia e o vínculo no perfil.
    var usuario = await auth.cadastrar(
      nome: nome,
      email: email,
      senha: senha,
    );
    final barbearia = repo.criarBarbearia(
      nomeBarbearia: nomeBarbearia,
      nomeDono: nome,
    );
    usuario = await auth.atualizarPerfil(
      usuario.copyWith(barbeariaId: barbearia.id),
    );
    _emitir(usuario: usuario);
    return usuario;
  }

  /// Conta logada ainda sem barbearia vinculada (ex.: entrou com
  /// Google ou conta antiga): cria a barbearia dela e vincula.
  /// Sem isso, a gestão NÃO deve cair numa barbearia de demonstração.
  Future<Usuario> criarMinhaBarbearia(String nomeBarbearia) async {
    final atual = state.usuario;
    if (atual == null) {
      throw StateError('Faça login para criar sua barbearia.');
    }
    final barbearia = repo.criarBarbearia(
      nomeBarbearia: nomeBarbearia,
      nomeDono: atual.nome,
    );
    final usuario = await auth.atualizarPerfil(
      atual.copyWith(barbeariaId: barbearia.id),
    );
    _emitir(usuario: usuario);
    return usuario;
  }

  Future<Usuario> entrarComGoogle() async {
    final usuario = await auth.entrarComGoogle();
    _emitir(usuario: usuario);
    return usuario;
  }

  Future<void> sair() async {
    await auth.sair();
    _emitir(limparUsuario: true);
  }

  /// Guarda a identificação do cliente para os próximos acessos.
  Future<void> identificarCliente(String nome, String telefone) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_chaveClienteNome, nome);
    await prefs.setString(_chaveClienteTelefone, telefone);
    _emitir(clienteNome: nome, clienteTelefone: telefone);
  }
}
