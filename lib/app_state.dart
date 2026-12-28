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

  bool get logado => usuario != null;
  String? get usuarioNome => usuario?.nome;
}

class AppCubit extends Cubit<AppState> {
  AppCubit(this.repo, this.auth)
      : super(AppState(barbearias: repo.barbearias(), versao: 0)) {
    _restaurar();
  }

  final Repositorio repo;
  final AuthRepository auth;

  static const _chaveClienteNome = 'navalha_cliente_nome';
  static const _chaveClienteTelefone = 'navalha_cliente_telefone';

  Future<void> _restaurar() async {
    final usuario = await auth.sessaoAtual();
    final prefs = await SharedPreferences.getInstance();
    emit(AppState(
      barbearias: repo.barbearias(),
      versao: state.versao + 1,
      usuario: usuario,
      clienteNome: prefs.getString(_chaveClienteNome),
      clienteTelefone: prefs.getString(_chaveClienteTelefone),
    ));
  }

  void _emitir({
    Usuario? usuario,
    bool limparUsuario = false,
    String? clienteNome,
    String? clienteTelefone,
  }) {
    emit(AppState(
      barbearias: repo.barbearias(),
      versao: state.versao + 1,
      usuario: limparUsuario ? null : (usuario ?? state.usuario),
      clienteNome: clienteNome ?? state.clienteNome,
      clienteTelefone: clienteTelefone ?? state.clienteTelefone,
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
    final barbearia = repo.criarBarbearia(
      nomeBarbearia: nomeBarbearia,
      nomeDono: nome,
    );
    try {
      final usuario = await auth.cadastrar(
        nome: nome,
        email: email,
        senha: senha,
        barbeariaId: barbearia.id,
      );
      _emitir(usuario: usuario);
      return usuario;
    } catch (_) {
      recarregar();
      rethrow;
    }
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
