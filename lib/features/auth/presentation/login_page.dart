import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app_state.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/design_system/widgets.dart';
import '../../../core/env.dart';
import '../../agendamento/presentation/meus_agendamentos_page.dart';
import '../../gestao/presentation/gestao_page.dart';
import '../../gestao/presentation/onboarding_page.dart';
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
  bool _senhaVisivel = false;
  String? _erro;
  String? _aviso;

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
              const SizedBox(height: AppSpacing.sm),
              Center(
                child: Chip(
                  avatar: Icon(
                    usuario.ehCliente ? Icons.person : Icons.storefront,
                    size: 18,
                  ),
                  label: Text(
                    usuario.ehCliente
                        ? 'Conta de cliente'
                        : 'Conta da barbearia',
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              if (!usuario.ehCliente) ...[
                FilledButton.icon(
                  icon: const Icon(Icons.storefront),
                  label: const Text('Abrir painel'),
                  onPressed: () => Navigator.of(context).pushReplacement(
                    MaterialPageRoute(builder: (_) => const GestaoPage()),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
              FilledButton.icon(
                icon: const Icon(Icons.event_note),
                label: const Text('Meus agendamentos'),
                onPressed: () => Navigator.of(context).pushReplacement(
                  MaterialPageRoute(
                    builder: (_) => const MeusAgendamentosPage(),
                  ),
                ),
              ),
              if (usuario.ehCliente) ...[
                const SizedBox(height: AppSpacing.xl),
                if (!widget.comoCliente)
                  const Text(
                    'Você entrou com uma conta de cliente. '
                    'Para gerenciar uma barbearia, crie a sua '
                    'com esta conta ou troque de conta.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.cinza),
                  ),
                const SizedBox(height: AppSpacing.md),
                TextField(
                  controller: _nomeBarbearia,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Nome da barbearia',
                    prefixIcon: Icon(Icons.storefront),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                OutlinedButton.icon(
                  icon: const Icon(Icons.storefront),
                  label: const Text('Criar minha barbearia'),
                  onPressed: _carregando ? null : _criarBarbearia,
                ),
              ],
              const SizedBox(height: AppSpacing.sm),
              OutlinedButton(
                onPressed: () async {
                  // Trocar de conta: sai e fica nesta tela, já no
                  // formulário da área escolhida (cliente/barbearia).
                  await cubit.sair();
                },
                child: const Text('Trocar de conta'),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.comoCliente ? 'Área do cliente' : 'Área da barbearia',
        ),
        actions: [SeloAmbiente(isProd: Env.isProd, label: Env.label)],
      ),
      body: ConteudoCentral(
        child: ListView(
          padding: paddingPagina(context),
          children: [
            Text(
              _criandoConta
                  ? 'Criar conta'
                  : widget.comoCliente
                      ? 'Entrar para ver seus agendamentos.'
                      : 'Entrar para gerenciar sua barbearia.',
              style: const TextStyle(color: AppColors.cinza),
            ),
            const SizedBox(height: AppSpacing.md),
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
              obscureText: !_senhaVisivel,
              decoration: InputDecoration(
                labelText: 'Senha',
                prefixIcon: const Icon(Icons.lock),
                suffixIcon: IconButton(
                  icon: Icon(
                    _senhaVisivel ? Icons.visibility_off : Icons.visibility,
                  ),
                  tooltip: _senhaVisivel ? 'Ocultar senha' : 'Mostrar senha',
                  onPressed: () =>
                      setState(() => _senhaVisivel = !_senhaVisivel),
                ),
              ),
            ),
            if (!_criandoConta)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: _carregando ? null : _esqueciSenha,
                  child: const Text('Esqueci a senha'),
                ),
              ),
            if (_erro != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(_erro!, style: const TextStyle(color: AppColors.erro)),
            ],
            if (_aviso != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(_aviso!, style: const TextStyle(color: AppColors.sucesso)),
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
                _aviso = null;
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

  /// Destino depois de entrar, pela área escolhida:
  /// - área do cliente: volta para onde estava (Meus
  ///   agendamentos/confirmação), seja cliente ou dono;
  /// - área da barbearia com conta de dono: painel;
  /// - área da barbearia com conta de cliente: fica nesta tela,
  ///   que vira "Minha conta" com o caminho para criar a
  ///   barbearia ou trocar de conta (sem beco sem saída).
  void _aposEntrar(Usuario usuario) {
    if (widget.comoCliente) {
      Navigator.of(context).pop();
    } else if (!usuario.ehCliente) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const GestaoPage()),
      );
    }
  }

  /// Cliente logado cria a própria barbearia com a mesma conta e
  /// já cai no painel dela.
  Future<void> _criarBarbearia() async {
    final nome = _nomeBarbearia.text.trim();
    if (nome.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Informe o nome da barbearia.')),
      );
      return;
    }
    setState(() => _carregando = true);
    try {
      final usuario = await context.read<AppCubit>().criarMinhaBarbearia(nome);
      if (!mounted) return;
      // Cadastro guiado: foto, equipe e serviços.
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => OnboardingPage(barbeariaId: usuario.barbeariaId!),
        ),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Não foi possível criar sua barbearia.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _carregando = false);
    }
  }

  /// "Esqueci a senha": pede o e-mail (já preenchido com o que
  /// estiver no campo) e envia o link de redefinição. A
  /// confirmação é a mesma exista conta ou não.
  Future<void> _esqueciSenha() async {
    final emailRecuperacao = TextEditingController(text: _email.text.trim());
    final email = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Recuperar senha'),
        content: TextField(
          controller: emailRecuperacao,
          keyboardType: TextInputType.emailAddress,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'E-mail',
            prefixIcon: Icon(Icons.email),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.of(context).pop(emailRecuperacao.text.trim()),
            child: const Text('Enviar'),
          ),
        ],
      ),
    );
    if (email == null || !mounted) return;
    if (!emailValido(email)) {
      setState(() {
        _erro = 'Informe um e-mail válido.';
        _aviso = null;
      });
      return;
    }
    setState(() {
      _carregando = true;
      _erro = null;
      _aviso = null;
    });
    try {
      await context.read<AppCubit>().recuperarSenha(email);
      if (!mounted) return;
      setState(() => _aviso =
          'Se houver conta com esse e-mail, enviamos o link de redefinição.');
    } on AuthException catch (e) {
      if (mounted) setState(() => _erro = e.mensagem);
    } catch (_) {
      if (mounted) {
        setState(() => _erro = 'Não consegui enviar agora. Tente de novo.');
      }
    } finally {
      if (mounted) setState(() => _carregando = false);
    }
  }

  Future<void> _enviar() async {
    final cubit = context.read<AppCubit>();
    setState(() {
      _carregando = true;
      _erro = null;
      _aviso = null;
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
      if (_criandoConta && !widget.comoCliente) {
        // Conta nova de dono: cadastro guiado da barbearia.
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) => OnboardingPage(barbeariaId: usuario.barbeariaId!),
          ),
        );
      } else {
        _aposEntrar(usuario);
      }
    } on AuthException catch (e) {
      setState(() => _erro = e.mensagem);
    } catch (_) {
      setState(() => _erro = 'Algo deu errado. Tente de novo.');
    } finally {
      if (mounted) setState(() => _carregando = false);
    }
  }
}
