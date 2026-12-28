import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app_state.dart';
import '../../../core/design_system/tokens.dart';

/// Login/cadastro apenas UI + estado fake no MVP.
/// Autenticação real: Firebase Auth (e-mail/senha e Google),
/// quando os projetos QA/prod existirem. Ver docs/ambientes.md.
class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _nome = TextEditingController();
  final _email = TextEditingController();
  final _senha = TextEditingController();

  @override
  void dispose() {
    _nome.dispose();
    _email.dispose();
    _senha.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.watch<AppCubit>();
    if (cubit.state.logado) {
      return Scaffold(
        appBar: AppBar(title: const Text('Minha conta')),
        body: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Olá, ${cubit.state.usuarioNome}',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: AppSpacing.lg),
              OutlinedButton(
                onPressed: () {
                  cubit.sair();
                  Navigator.of(context).pop();
                },
                child: const Text('Sair'),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Entrar')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          const Text(
            'Conta demo do MVP. O login de verdade entra com o '
            'Firebase Auth.',
            style: TextStyle(color: AppColors.cinza),
          ),
          const SizedBox(height: AppSpacing.lg),
          TextField(
            controller: _nome,
            decoration: const InputDecoration(labelText: 'Seu nome'),
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(labelText: 'E-mail'),
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _senha,
            obscureText: true,
            decoration: const InputDecoration(labelText: 'Senha'),
          ),
          const SizedBox(height: AppSpacing.lg),
          FilledButton(
            onPressed: () {
              final nome =
                  _nome.text.trim().isEmpty ? 'Você (demo)' : _nome.text.trim();
              cubit.entrar(nome);
              Navigator.of(context).pop();
            },
            child: const Text('Entrar / criar conta'),
          ),
        ],
      ),
    );
  }
}
