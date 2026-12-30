import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app_state.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/design_system/widgets.dart';
import '../../../core/env.dart';
import '../../agendamento/presentation/meus_agendamentos_page.dart';
import '../../gestao/presentation/gestao_page.dart';
import '../domain/auth_repository.dart';

/// Entrar / criar conta. No modo padrão é a conta do dono (ou
/// barbeiro); com [comoCliente], é a conta opcional do cliente
/// (feature 19), sem barbearia e sem acesso à gestão.
///
/// Por trás está o [AuthRepository] ativo (Firebase quando
/// conectado; fake só como fallback sem Firebase). O card "Conta
/// demo" só aparece se esse auth oferecer a credencial demo do
/// modo — com Firebase, ela não existe e não é exibida.
class LoginPage extends StatefulWidget {
  const LoginPage({super.key, this.comoCliente = false});

  final bool comoCliente;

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
        appBar: AppBar(title: const Text('Minha conta')),
        body: ConteudoCentral(
          child: ListView(
            padding: paddingPagina(context),
            children: [
              const SizedBox(height: AppSpacing.lg),
              AvatarRente(nome: usuario.nome, tamanho: 76),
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
              if (usuario.ehCliente)
                FilledButton.icon(
                  icon: const Icon(Icons.event_note),
                  label: const Text('Meus agendamentos'),
                  onPressed: () => Navigator.of(context).pushReplacement(
                    MaterialPageRoute(
                      builder: (_) => const MeusAgendamentosPage(),
                    ),
                  ),
                )
              else
                FilledButton.icon(
                  icon: const Icon(Icons.storefront),
                  label: const Text('Abrir painel'),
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
        title: Text(_criandoConta ? 'Criar conta' : 'Entrar'),
        actions: [SeloAmbiente(isProd: Env.isProd, label: Env.label)],
      ),
      body: ConteudoCentral(
        child: ListView(
          padding: paddingPagina(context),
          children: [
            if (_criandoConta) ...[
              TextField(
                controller: _nome,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Seu nome',
                  prefixIcon: Icon(Icons.person),
                ),
              ),
              if (!widget.comoCliente) ...[
                const SizedBox(height: AppSpacing.md),
                TextField(
                  controller: _nomeBarbearia,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Nome da barbearia',
                    prefixIcon: Icon(Icons.storefront),
                  ),
                ),
              ],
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
                        ? 'Criar conta'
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
                        final usuario = await context
                            .read<AppCubit>()
                            .entrarComGoogle(comoCliente: widget.comoCliente);
                        if (context.mounted) _aposEntrar(usuario);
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
                _criandoConta ? 'Já tenho conta' : 'Criar conta',
              ),
            ),
            if ((widget.comoCliente
                    ? cubit.auth.contaDemoCliente
                    : cubit.auth.contaDemo)
                case final contaDemo?) ...[
              const SizedBox(height: AppSpacing.lg),
              Card(
                child: ListTile(
                  leading: const Icon(
                    Icons.science,
                    color: AppColors.ambar,
                  ),
                  title: const Text('Conta demo'),
                  subtitle: Text(
                    '${contaDemo.email} · senha ${contaDemo.senha}',
                  ),
                  trailing: TextButton(
                    onPressed: () {
                      setState(() {
                        _criandoConta = false;
                        _email.text = contaDemo.email;
                        _senha.text = contaDemo.senha;
                      });
                    },
                    child: const Text('Usar'),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// Cliente volta para onde estava (Meus agendamentos/confirmação);
  /// dono vai para o painel. Conta de cliente nunca cai na gestão.
  void _aposEntrar(Usuario usuario) {
    if (widget.comoCliente || usuario.ehCliente) {
      Navigator.of(context).pop();
    } else {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const GestaoPage()),
      );
    }
  }

  Future<void> _enviar() async {
    final cubit = context.read<AppCubit>();
    setState(() {
      _carregando = true;
      _erro = null;
    });
    try {
      final Usuario usuario;
      if (_criandoConta && widget.comoCliente) {
        usuario = await cubit.cadastrarCliente(
          nome: _nome.text,
          email: _email.text,
          senha: _senha.text,
        );
      } else if (_criandoConta) {
        if (_nomeBarbearia.text.trim().length < 2) {
          throw const AuthException('Informe o nome da barbearia.');
        }
        usuario = await cubit.cadastrarDono(
          nome: _nome.text,
          email: _email.text,
          senha: _senha.text,
          nomeBarbearia: _nomeBarbearia.text,
        );
      } else {
        usuario = await cubit.entrar(_email.text, _senha.text);
      }
      if (!mounted) return;
      _aposEntrar(usuario);
    } on AuthException catch (e) {
      setState(() => _erro = e.mensagem);
    } catch (_) {
      setState(() => _erro = 'Algo deu errado. Tente de novo.');
    } finally {
      if (mounted) setState(() => _carregando = false);
    }
  }
}
