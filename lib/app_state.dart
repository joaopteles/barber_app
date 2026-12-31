import 'dart:convert';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data/models.dart';
import 'data/repositorio.dart';
import 'features/auth/domain/auth_repository.dart';

/// Estado global do app.
///
/// Autenticação passa por [AuthRepository]: Firebase quando
/// conectado, fake só como fallback sem Firebase. Conta de
/// cliente é opcional (feature 19): sem conta, o cliente agenda
/// com nome + WhatsApp e os agendamentos ficam guardados neste
/// aparelho; logado, eles são vinculados à conta.
class AppState {
  const AppState({
    required this.barbearias,
    required this.versao,
    this.usuario,
    this.clienteNome,
    this.clienteTelefone,
    this.agendamentosLocaisIds = const [],
    this.aviso,
  });

  final List<Barbearia> barbearias;

  /// Incrementa a cada mutação para reconstruir as telas.
  final int versao;

  /// Usuário autenticado — dono, barbeiro ou cliente
  /// (null = visitante).
  final Usuario? usuario;

  /// Identificação leve do cliente (nome + WhatsApp do último
  /// agendamento), para "Meus agendamentos" sem conta.
  final String? clienteNome;
  final String? clienteTelefone;

  /// Ids dos agendamentos feitos neste aparelho, para "Meus
  /// agendamentos" sem conta e para vincular à conta ao logar.
  final List<String> agendamentosLocaisIds;

  /// Aviso de infraestrutura (ex.: Firestore sem regras publicadas,
  /// rodando em modo demo). Null = tudo conectado.
  final String? aviso;

  bool get logado => usuario != null;
  bool get ehCliente => usuario?.ehCliente ?? false;
  bool get ehDono => usuario?.ehDono ?? false;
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
  static const _chaveAgendamentosLocais = 'rente_agendamentos_locais';
  // Chaves do nome antigo (Navalha), lidas como fallback na migração.
  static const _chaveClienteNomeLegado = 'navalha_cliente_nome';
  static const _chaveClienteTelefoneLegado = 'navalha_cliente_telefone';

  Future<void> _restaurar() async {
    final usuario = await auth.sessaoAtual();
    final prefs = await SharedPreferences.getInstance();
    final ids = _lerIdsLocais(prefs);
    final telefone = prefs.getString(_chaveClienteTelefone) ??
        prefs.getString(_chaveClienteTelefoneLegado);
    await repo.sincronizarUsuario(
      usuario,
      agendamentosLocaisIds: ids,
    );
    var usuarioAtual = usuario;
    if (usuarioAtual != null && telefone != null) {
      await repo.vincularAgendamentosLocais(
        clienteUid: usuarioAtual.id,
        telefone: telefone,
        agendamentosLocaisIds: ids,
      );
      usuarioAtual = await _vincularPorTelefone(usuarioAtual, telefone);
    }
    if (isClosed) return;
    emit(AppState(
      barbearias: repo.barbearias(),
      versao: state.versao + 1,
      usuario: usuarioAtual,
      clienteNome: prefs.getString(_chaveClienteNome) ??
          prefs.getString(_chaveClienteNomeLegado),
      clienteTelefone: telefone,
      agendamentosLocaisIds: ids,
      aviso: state.aviso,
    ));
  }

  List<String> _lerIdsLocais(SharedPreferences prefs) {
    try {
      final bruto = prefs.getString(_chaveAgendamentosLocais);
      if (bruto == null) return const [];
      return (jsonDecode(bruto) as List).map((e) => '$e').toList();
    } catch (_) {
      return const [];
    }
  }

  void _emitir({
    Usuario? usuario,
    bool limparUsuario = false,
    String? clienteNome,
    String? clienteTelefone,
    List<String>? agendamentosLocaisIds,
  }) {
    if (isClosed) return;
    emit(AppState(
      barbearias: repo.barbearias(),
      versao: state.versao + 1,
      usuario: limparUsuario ? null : (usuario ?? state.usuario),
      clienteNome: clienteNome ?? state.clienteNome,
      clienteTelefone: clienteTelefone ?? state.clienteTelefone,
      agendamentosLocaisIds:
          agendamentosLocaisIds ?? state.agendamentosLocaisIds,
      aviso: state.aviso,
    ));
  }

  void recarregar() => _emitir();

  /// Depois de logar/cadastrar: carrega o que a conta pode ver e
  /// vincula os agendamentos feitos sem conta neste aparelho
  /// (mesmo WhatsApp informado).
  Future<Usuario> _aposLogin(Usuario usuario) async {
    await repo.sincronizarUsuario(
      usuario,
      agendamentosLocaisIds: state.agendamentosLocaisIds,
    );
    var atual = usuario;
    final telefone = state.clienteTelefone ?? usuario.telefone;
    if (telefone != null && telefone.isNotEmpty) {
      await repo.vincularAgendamentosLocais(
        clienteUid: atual.id,
        telefone: telefone,
        agendamentosLocaisIds: state.agendamentosLocaisIds,
      );
      atual = await _vincularPorTelefone(atual, telefone);
    }
    _emitir(
      usuario: atual,
      clienteNome: state.clienteNome ?? atual.nome,
      clienteTelefone: telefone,
    );
    return atual;
  }

  /// Salva o WhatsApp no perfil (as regras comparam os dígitos) e
  /// vincula à conta os agendamentos sem conta com esse número:
  /// manual do dono ou feito sem conta em outro aparelho, que sem
  /// isso não aparecem em "Meus agendamentos" nem dá para avaliar
  /// (feature 35).
  Future<Usuario> _vincularPorTelefone(Usuario usuario, String telefone) async {
    var atual = usuario;
    if (digitosTelefone(atual.telefone ?? '') != digitosTelefone(telefone)) {
      atual = await auth.atualizarPerfil(atual.copyWith(telefone: telefone));
    }
    await repo.vincularPorTelefone(
      clienteUid: atual.id,
      telefone: telefone,
    );
    return atual;
  }

  /// "Buscar pelo WhatsApp" em Meus agendamentos: cliente logado
  /// informa o número usado ao agendar (sem conta ou no balcão) e
  /// o histórico dele é vinculado à conta. Retorna quantos
  /// agendamentos foram encontrados/vinculados.
  Future<int> buscarPorWhatsApp(String telefone) async {
    final usuario = state.usuario;
    if (usuario == null) {
      throw StateError('Entre na sua conta para buscar pelo WhatsApp.');
    }
    if (digitosTelefone(telefone).length < 10) {
      throw StateError('Informe o WhatsApp com DDD.');
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_chaveClienteTelefone, telefone);
    var atual = usuario;
    if (digitosTelefone(atual.telefone ?? '') != digitosTelefone(telefone)) {
      atual = await auth.atualizarPerfil(atual.copyWith(telefone: telefone));
    }
    final locais = await repo.vincularAgendamentosLocais(
      clienteUid: atual.id,
      telefone: telefone,
      agendamentosLocaisIds: state.agendamentosLocaisIds,
    );
    final porTelefone = await repo.vincularPorTelefone(
      clienteUid: atual.id,
      telefone: telefone,
    );
    await repo.sincronizarUsuario(
      atual,
      agendamentosLocaisIds: state.agendamentosLocaisIds,
    );
    _emitir(usuario: atual, clienteTelefone: telefone);
    return locais + porTelefone;
  }

  Future<Usuario> entrar(String email, String senha) async {
    final usuario = await auth.entrar(email: email, senha: senha);
    return _aposLogin(usuario);
  }

  /// "Esqueci a senha": envia o e-mail de redefinição. Não revela
  /// se a conta existe (ver AuthRepository.recuperarSenha).
  Future<void> recuperarSenha(String email) =>
      auth.recuperarSenha(email: email);

  /// Cadastro de cliente (opcional): conta sem barbearia, só
  /// para ver os próprios agendamentos em qualquer aparelho.
  Future<Usuario> cadastrarCliente({
    required String nome,
    required String email,
    required String senha,
  }) async {
    final usuario = await auth.cadastrarCliente(
      nome: nome,
      email: email,
      senha: senha,
    );
    return _aposLogin(usuario);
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
      donoUid: usuario.id,
    );
    usuario = await auth.atualizarPerfil(
      usuario.copyWith(barbeariaId: barbearia.id),
    );
    return _aposLogin(usuario);
  }

  /// Conta ainda sem barbearia vinculada (ex.: entrou com Google,
  /// conta antiga ou conta criada como cliente): cria a barbearia
  /// dela, vincula e promove o papel para dono. Sem isso, a gestão
  /// NÃO deve cair numa barbearia de demonstração — e quem entrou
  /// como cliente não fica num beco sem saída ao tocar
  /// "Sou barbearia": cria a dele com a mesma conta.
  Future<Usuario> criarMinhaBarbearia(String nomeBarbearia) async {
    final atual = state.usuario;
    if (atual == null) {
      throw StateError('Faça login para criar sua barbearia.');
    }
    if (atual.ehDono) return atual;
    final barbearia = repo.criarBarbearia(
      nomeBarbearia: nomeBarbearia,
      nomeDono: atual.nome,
      donoUid: atual.id,
    );
    final usuario = await auth.atualizarPerfil(
      atual.copyWith(papel: Papel.dono, barbeariaId: barbearia.id),
    );
    return _aposLogin(usuario);
  }

  Future<Usuario> entrarComGoogle({bool comoCliente = false}) async {
    final usuario = comoCliente
        ? await auth.entrarComGoogleCliente()
        : await auth.entrarComGoogle();
    return _aposLogin(usuario);
  }

  /// Cancela a assinatura da barbearia do dono (sem fidelidade):
  /// acesso até o fim do período, sem cobrança nova.
  Future<void> cancelarAssinatura() async {
    final barbeariaId = state.usuario?.barbeariaId;
    if (barbeariaId == null) {
      throw StateError('Só o dono cancela a assinatura.');
    }
    await repo.cancelarAssinatura(barbeariaId);
    _emitir();
  }

  /// Exclui a conta do cliente e os dados pessoais dele (LGPD).
  Future<void> excluirContaCliente() async {
    final usuario = state.usuario;
    if (usuario == null) throw StateError('Você não está logado.');
    await repo.excluirDadosCliente(usuario.id);
    await auth.excluirConta();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_chaveClienteNome);
    await prefs.remove(_chaveClienteTelefone);
    await prefs.remove(_chaveAgendamentosLocais);
    await repo.sincronizarUsuario(null);
    _emitir(limparUsuario: true, agendamentosLocaisIds: const []);
  }

  /// Exclui a barbearia, os dados dela e a conta do dono (LGPD).
  /// Irreversível: a tela pede confirmação forte antes.
  Future<void> excluirBarbeariaEConta() async {
    final usuario = state.usuario;
    final barbeariaId = usuario?.barbeariaId;
    if (usuario == null || barbeariaId == null) {
      throw StateError('Só o dono exclui a barbearia.');
    }
    await repo.excluirBarbearia(barbeariaId);
    await repo.excluirDadosCliente(usuario.id);
    await auth.excluirConta();
    await repo.sincronizarUsuario(null);
    _emitir(limparUsuario: true);
  }

  Future<void> sair() async {
    await auth.sair();
    await repo.sincronizarUsuario(
      null,
      agendamentosLocaisIds: state.agendamentosLocaisIds,
    );
    _emitir(limparUsuario: true);
  }

  /// Guarda a identificação do cliente para os próximos acessos.
  Future<void> identificarCliente(String nome, String telefone) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_chaveClienteNome, nome);
    await prefs.setString(_chaveClienteTelefone, telefone);
    _emitir(clienteNome: nome, clienteTelefone: telefone);
  }

  /// Guarda o id de um agendamento feito neste aparelho, para
  /// "Meus agendamentos" sem conta e vínculo ao logar depois.
  Future<void> registrarAgendamentoLocal(String agendamentoId) async {
    if (state.agendamentosLocaisIds.contains(agendamentoId)) return;
    final ids = [...state.agendamentosLocaisIds, agendamentoId];
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_chaveAgendamentosLocais, jsonEncode(ids));
    _emitir(agendamentosLocaisIds: ids);
  }
}
