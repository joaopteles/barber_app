import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app_state.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/design_system/widgets.dart';
import '../../../core/env.dart';
import '../../gestao/presentation/gestao_page.dart';
import '../data/auth_fake.dart';
import '../domain/auth_repository.dart';

/// Entrar / criar conta do dono (ou barbeiro).
///
/// Por trás está o [AuthRepository]: hoje fake com sessão salva no
/// aparelho; com as configs do Firebase, vira Firebase Auth sem
/// mudar esta tela. Cliente final não precisa de conta.
class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  bool _criandoConta = false;
  bool _carregando = false;
  String? _erro;

  final _nome = TextEditingController();
  final _nomeBarbearia = TextEditingController();
  final _email = TextEditingController();
  final _senha = TextEditingController();

  @override
  void dispose() {
    _nome.dispose();
    _nomeBarbearia.dispose();
    _email.dispose();
    _senha.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.watch<AppCubit>();
    final usuario = cubit.state.usuario;

    if (usuario != null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Conta da barbearia')),
        body: ConteudoCentral(
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [
              const SizedBox(height: AppSpacing.lg),
              AvatarNavalha(nome: usuario.nome, tamanho: 76),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Olá, ${usuario.nome}',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              Text(
                usuario.email,
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.cinza),
              ),
              const SizedBox(height: AppSpacing.lg),
              FilledButton.icon(
                icon: const Icon(Icons.storefront),
                label: const Text('Abrir painel da barbearia'),
                onPressed: () => Navigator.of(context).pushReplacement(
                  MaterialPageRoute(builder: (_) => const GestaoPage()),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              OutlinedButton(
                onPressed: () async {
                  await cubit.sair();
                  if (context.mounted) Navigator.of(context).pop();
                },
                child: const Text('Sair'),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _criandoConta
              ? 'Sou barbearia · Criar conta'
              : 'Sou barbearia · Entrar',
        ),
        actions: [
          if (!Env.isProd)
            Chip(
              label: Text(Env.label),
              visualDensity: VisualDensity.compact,
            ),
        ],
      ),
      body: ConteudoCentral(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            SeloAmbiente(isProd: Env.isProd, label: Env.label),
            const SizedBox(height: AppSpacing.md),
            const Align(
              alignment: Alignment.centerLeft,
              child: SeloArea.barbearia(),
            ),
            const SizedBox(height: AppSpacing.sm),
            const Text(
              'Esta é a entrada do dono/barbeiro. Cliente não '
              'precisa de conta: agenda pelo link da barbearia.',
              style: TextStyle(color: AppColors.cinza),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              _criandoConta
                  ? 'SUA BARBEARIA\nNO NAVALHA'
                  : 'BEM-VINDO\nDE VOLTA',
              style: Theme.of(context).textTheme.displayMedium,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              _criandoConta
                  ? 'Crie a conta, ganhe o link da sua barbearia e '
                      'comece a receber agendamentos. Plano a partir '
                      'de R\$ 39,90/mês, com teste grátis.'
                  : 'Entre para ver a agenda, o link e a gestão '
                      'da sua barbearia.',
              style: const TextStyle(color: AppColors.cinza),
            ),
            const SizedBox(height: AppSpacing.lg),
            if (_criandoConta) ...[
              TextField(
                controller: _nome,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Seu nome',
                  prefixIcon: Icon(Icons.person),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: _nomeBarbearia,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Nome da barbearia',
                  hintText: 'Ex.: Dom Corte',
                  prefixIcon: Icon(Icons.storefront),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
            ],
            TextField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                labelText: 'E-mail',
                prefixIcon: Icon(Icons.email),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _senha,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Senha',
                prefixIcon: Icon(Icons.lock),
              ),
            ),
            if (_erro != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(_erro!, style: const TextStyle(color: AppColors.erro)),
            ],
            const SizedBox(height: AppSpacing.lg),
            FilledButton(
              onPressed: _carregando ? null : _enviar,
              child: Text(
                _carregando
                    ? 'Aguarde…'
                    : _criandoConta
                        ? 'Criar conta e minha barbearia'
                        : 'Entrar',
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            OutlinedButton.icon(
              icon: const Icon(Icons.g_mobiledata, size: 28),
              label: const Text('Entrar com Google'),
              onPressed: _carregando
                  ? null
                  : () async {
                      setState(() {
                        _carregando = true;
                        _erro = null;
                      });
                      try {
                        await context.read<AppCubit>().entrarComGoogle();
                        if (context.mounted) {
                          Navigator.of(context).pushReplacement(
                            MaterialPageRoute(
                              builder: (_) => const GestaoPage(),
                            ),
                          );
                        }
                      } on AuthException catch (e) {
                        setState(() => _erro = e.mensagem);
                      } catch (_) {
                        setState(() =>
                            _erro = 'Não consegui entrar com Google agora.');
                      } finally {
                        if (mounted) setState(() => _carregando = false);
                      }
                    },
            ),
            TextButton(
              onPressed: () => setState(() {
                _criandoConta = !_criandoConta;
                _erro = null;
              }),
              child: Text(
                _criandoConta
                    ? 'Já tenho conta — entrar'
                    : 'Ainda não tenho conta — criar a minha',
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Card(
              child: ListTile(
                leading: const Icon(
                  Icons.science,
                  color: AppColors.ambar,
                ),
                title: const Text('Conta demo da Dom Corte'),
                subtitle: const Text(
                  '${AuthRepositoryFake.emailDemo} · '
                  'senha ${AuthRepositoryFake.senhaDemo}',
                ),
                trailing: TextButton(
                  onPressed: () {
                    setState(() {
                      _criandoConta = false;
                      _email.text = AuthRepositoryFake.emailDemo;
                      _senha.text = AuthRepositoryFake.senhaDemo;
                    });
                  },
                  child: const Text('Usar'),
                ),
              ),
            ),
            const Padding(
              padding: EdgeInsets.only(top: AppSpacing.md),
              child: Text(
                'Conta real no Firebase Auth. A conta demo acima só '
                'funciona se o app cair para o modo demonstração.',
                style: TextStyle(color: AppColors.cinza, fontSize: 12),
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _enviar() async {
    final cubit = context.read<AppCubit>();
    setState(() {
      _carregando = true;
      _erro = null;
    });
    try {
      if (_criandoConta) {
        if (_nomeBarbearia.text.trim().length < 2) {
          throw const AuthException('Informe o nome da barbearia.');
        }
        await cubit.cadastrarDono(
          nome: _nome.text,
          email: _email.text,
          senha: _senha.text,
          nomeBarbearia: _nomeBarbearia.text,
        );
      } else {
        await cubit.entrar(_email.text, _senha.text);
      }
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const GestaoPage()),
      );
    } on AuthException catch (e) {
      setState(() => _erro = e.mensagem);
    } catch (_) {
      setState(() => _erro = 'Algo deu errado. Tente de novo.');
    } finally {
      if (mounted) setState(() => _carregando = false);
    }
  }
}
