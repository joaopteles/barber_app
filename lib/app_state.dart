import 'package:flutter_bloc/flutter_bloc.dart';

import 'data/models.dart';
import 'data/repositorio.dart';

/// Estado global simples do MVP. Autenticação real entra com o
/// Firebase Auth; por enquanto o usuário demo alterna entre
/// cliente e dono para testar os dois lados.
class AppState {
  const AppState({
    required this.barbearias,
    required this.versao,
    this.usuarioNome,
    this.modoDono = false,
  });

  final List<Barbearia> barbearias;

  /// Incrementa a cada mutação para reconstruir as telas.
  final int versao;
  final String? usuarioNome;
  final bool modoDono;

  bool get logado => usuarioNome != null;
}

class AppCubit extends Cubit<AppState> {
  AppCubit(this.repo)
      : super(AppState(barbearias: repo.barbearias(), versao: 0));

  final Repositorio repo;

  void _atualizar({String? usuarioNome, bool? modoDono, bool sair = false}) {
    emit(AppState(
      barbearias: repo.barbearias(),
      versao: state.versao + 1,
      usuarioNome: sair ? null : (usuarioNome ?? state.usuarioNome),
      modoDono: modoDono ?? state.modoDono,
    ));
  }

  void entrar(String nome) => _atualizar(usuarioNome: nome);
  void sair() => _atualizar(sair: true, modoDono: false);
  void alternarModoDono(bool valor) => _atualizar(modoDono: valor);
  void recarregar() => _atualizar();
}
