import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app_state.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/design_system/widgets.dart';
import '../../../core/env.dart';
import '../../../data/models.dart';
import '../../../data/repositorio.dart';
import 'gestao_page.dart';
import 'horarios_section.dart';

/// Cadastro guiado da barbearia (onboarding): nome e foto,
/// equipe com os horários de cada barbeiro, serviços com preço,
/// duração e foto. Entra logo depois de criar a conta/barbearia
/// e pode ser refeito em Ajustes → Nome e foto. Tudo continua
/// editável depois em Ajustes; pular não perde nada, só deixa
/// para configurar depois.
class OnboardingPage extends StatefulWidget {
  const OnboardingPage({super.key, required this.barbeariaId});

  final String barbeariaId;

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  int _passo = 0;
  final _nome = TextEditingController();
  String? _foto;
  bool _iniciado = false;
  String? _erro;

  static const _titulos = [
    'Sua barbearia',
    'Sua equipe',
    'Seus serviços',
    'Tudo pronto',
  ];

  @override
  void dispose() {
    _nome.dispose();
    super.dispose();
  }

  Barbearia? _barbearia(AppCubit cubit) => cubit.repo
      .barbearias()
      .where((b) => b.id == widget.barbeariaId)
      .primeiroOuNulo;

  void _irPainel() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const GestaoPage()),
    );
  }

  void _continuar(Barbearia barbearia) {
    final cubit = context.read<AppCubit>();
    if (_passo == 0) {
      final nome = _nome.text.trim();
      if (nome.length < 2) {
        setState(() => _erro = 'Informe o nome da barbearia.');
        return;
      }
      cubit.repo.atualizarBarbearia(
        barbearia.copyWith(
          nome: nome,
          fotoUrl: _foto,
          capaUrl: _foto,
          limparFoto: _foto == null,
        ),
      );
      cubit.recarregar();
    }
    setState(() {
      _erro = null;
      _passo++;
    });
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.watch<AppCubit>();
    final barbearia = _barbearia(cubit);
    if (barbearia == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Cadastrar barbearia')),
        body: const Center(child: Text('Barbearia não encontrada.')),
      );
    }
    if (!_iniciado) {
      _iniciado = true;
      _nome.text = barbearia.nome;
      _foto = barbearia.capaUrl ?? barbearia.fotoUrl;
    }
    final equipe = cubit.repo.barbeiros(barbearia.id);
    final servicos = cubit.repo.servicos(barbearia.id);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Cadastrar barbearia'),
        actions: [SeloAmbiente(isProd: Env.isProd, label: Env.label)],
      ),
      body: ConteudoCentral(
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(
                margemPagina(context),
                AppSpacing.md,
                margemPagina(context),
                0,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Passo ${_passo + 1} de ${_titulos.length} · '
                    '${_titulos[_passo]}',
                    style: const TextStyle(
                      color: AppColors.cinza,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  LinearProgressIndicator(
                    value: (_passo + 1) / _titulos.length,
                    color: AppColors.dourado,
                    backgroundColor: AppColors.grafiteBorda,
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: paddingPagina(context),
                children: [
                  Text(
                    _titulos[_passo].toUpperCase(),
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  if (_passo == 0) ...[
                    TextField(
                      controller: _nome,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Nome da barbearia',
                        prefixIcon: Icon(Icons.storefront),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    const Text(
                      'Foto da barbearia',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const Text(
                      'É a foto que o cliente vê na lista e na '
                      'página da sua barbearia.',
                      style: TextStyle(color: AppColors.cinza),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    SeletorFoto(
                      fotoAtual: _foto,
                      rotulo: 'foto da barbearia',
                      onMudou: (foto) => _foto = foto,
                    ),
                  ],
                  if (_passo == 1) ...[
                    const Text(
                      'Quem atende na sua barbearia. Toque num '
                      'barbeiro para ajustar os horários dele.',
                      style: TextStyle(color: AppColors.cinza),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    for (final b in equipe)
                      Card(
                        child: ListTile(
                          leading:
                              AvatarRente(nome: b.nome, fotoUrl: b.fotoUrl),
                          title: Text(b.nome),
                          subtitle: Text(
                            '${b.papel == Papel.dono ? 'Você · ' : ''}'
                            'Hoje: ${resumoIntervalos(b.jornada[DateTime.now().weekday] ?? const [])}',
                          ),
                          trailing: const Icon(Icons.edit),
                          onTap: () => _editarBarbeiro(barbearia, b),
                        ),
                      ),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.person_add),
                      label: const Text('Adicionar barbeiro'),
                      onPressed: () => _adicionarBarbeiro(barbearia),
                    ),
                  ],
                  if (_passo == 2) ...[
                    const Text(
                      'O que você oferece, com preço e duração. '
                      'A foto ajuda o cliente a reconhecer o serviço.',
                      style: TextStyle(color: AppColors.cinza),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    for (final s in servicos)
                      Card(
                        child: ListTile(
                          leading: FotoRente(
                            url: s.fotoUrl,
                            altura: 48,
                            largura: 48,
                            raio: AppRadius.sm,
                          ),
                          title: Text(s.nome),
                          subtitle: Text(
                            '${s.duracaoMinutos} min · '
                            '${formatarPreco(s.preco)}',
                          ),
                          trailing: const Icon(Icons.edit),
                          onTap: () => _editarServico(s),
                        ),
                      ),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.add),
                      label: const Text('Adicionar serviço'),
                      onPressed: () => _adicionarServico(barbearia),
                    ),
                  ],
                  if (_passo == 3) ...[
                    FotoRente(
                      url: barbearia.capaUrl ?? barbearia.fotoUrl,
                      altura: 180,
                      raio: AppRadius.md,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      barbearia.nome,
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    Text(
                      '${equipe.length} barbeiro(s) · '
                      '${servicos.length} serviço(s)',
                      style: const TextStyle(color: AppColors.cinza),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    const Text(
                      'Seu link de agendamento fica na aba Meu link. '
                      'Nome, foto, equipe e serviços você ajusta '
                      'quando quiser em Ajustes.',
                    ),
                  ],
                  if (_erro != null) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      _erro!,
                      style: const TextStyle(color: AppColors.erro),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.lg),
                  if (_passo < 3)
                    FilledButton(
                      onPressed: () => _continuar(barbearia),
                      child: const Text('Continuar'),
                    )
                  else
                    FilledButton.icon(
                      icon: const Icon(Icons.dashboard),
                      label: const Text('Ir para o painel'),
                      onPressed: _irPainel,
                    ),
                  const SizedBox(height: AppSpacing.sm),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      if (_passo > 0)
                        TextButton(
                          onPressed: () => setState(() => _passo--),
                          child: const Text('Voltar'),
                        )
                      else
                        const SizedBox.shrink(),
                      if (_passo < 3)
                        TextButton(
                          onPressed: _irPainel,
                          child: const Text('Pular e ir ao painel'),
                        ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xl),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _adicionarBarbeiro(Barbearia barbearia) async {
    final cubit = context.read<AppCubit>();
    final novo = await showDialog<Barbeiro>(
      context: context,
      builder: (_) => _ModalBarbeiroOnboarding(
        barbeiro: Barbeiro(
          id: '',
          barbeariaId: barbearia.id,
          nome: '',
          jornada: jornadaPadrao(),
        ),
        novo: true,
      ),
    );
    if (novo != null && novo.nome.trim().isNotEmpty) {
      cubit.repo.adicionarBarbeiro(
        barbearia.id,
        novo.nome.trim(),
        jornada: novo.jornada,
      );
      cubit.recarregar();
    }
  }

  Future<void> _editarBarbeiro(Barbearia barbearia, Barbeiro barbeiro) async {
    final cubit = context.read<AppCubit>();
    final editado = await showDialog<Barbeiro>(
      context: context,
      builder: (_) => _ModalBarbeiroOnboarding(barbeiro: barbeiro),
    );
    if (editado != null) {
      cubit.repo.salvarBarbeiro(editado);
      cubit.recarregar();
    }
  }

  Future<void> _adicionarServico(Barbearia barbearia) async {
    final cubit = context.read<AppCubit>();
    final novo = await showDialog<Servico>(
      context: context,
      builder: (_) => _ModalServicoOnboarding(
        servico: Servico(
          id: 's${DateTime.now().microsecondsSinceEpoch}',
          barbeariaId: barbearia.id,
          nome: '',
          duracaoMinutos: 30,
          preco: 35,
        ),
        novo: true,
      ),
    );
    if (novo != null) {
      cubit.repo.salvarServico(novo);
      cubit.recarregar();
    }
  }

  Future<void> _editarServico(Servico servico) async {
    final cubit = context.read<AppCubit>();
    final editado = await showDialog<Servico>(
      context: context,
      builder: (_) => _ModalServicoOnboarding(servico: servico),
    );
    if (editado != null) {
      cubit.repo.salvarServico(editado);
      cubit.recarregar();
    }
  }
}

/// Nome + horários do barbeiro no cadastro guiado. Foto e
/// comissão ficam em Ajustes → Equipe e comissões.
class _ModalBarbeiroOnboarding extends StatefulWidget {
  const _ModalBarbeiroOnboarding({required this.barbeiro, this.novo = false});

  final Barbeiro barbeiro;
  final bool novo;

  @override
  State<_ModalBarbeiroOnboarding> createState() =>
      _ModalBarbeiroOnboardingState();
}

class _ModalBarbeiroOnboardingState extends State<_ModalBarbeiroOnboarding> {
  late final _nome = TextEditingController(text: widget.barbeiro.nome);
  late Map<int, List<(int, int)>> _jornada = {
    for (final e in widget.barbeiro.jornada.entries) e.key: [...e.value],
  };
  String? _erro;

  @override
  void dispose() {
    _nome.dispose();
    super.dispose();
  }

  void _salvar() {
    final nome = _nome.text.trim();
    if (nome.isEmpty) {
      setState(() => _erro = 'Informe o nome do barbeiro.');
      return;
    }
    Navigator.of(context).pop(
      widget.barbeiro.copyWith(nome: nome, jornada: _jornada),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ModalRente(
      titulo: widget.novo ? 'Novo barbeiro' : 'Editar barbeiro',
      rotuloPrincipal: 'Salvar barbeiro',
      onPrincipal: _salvar,
      conteudo: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _nome,
            autofocus: widget.novo,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Nome do barbeiro',
              prefixIcon: Icon(Icons.person),
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            _nome.text.trim().isEmpty
                ? 'Horários do barbeiro'
                : 'Horários de ${_nome.text.trim()}',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          const Text(
            'Quando ele atende, dia a dia.',
            style: TextStyle(color: AppColors.cinza),
          ),
          const SizedBox(height: AppSpacing.sm),
          EditorHorariosSemana(
            horarios: _jornada,
            onSalvar: (novos) => setState(() => _jornada = novos),
          ),
          if (_erro != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(_erro!, style: const TextStyle(color: AppColors.erro)),
          ],
        ],
      ),
    );
  }
}

/// Serviço no cadastro guiado: nome, preço, duração e foto
/// exemplificando o serviço.
class _ModalServicoOnboarding extends StatefulWidget {
  const _ModalServicoOnboarding({required this.servico, this.novo = false});

  final Servico servico;
  final bool novo;

  @override
  State<_ModalServicoOnboarding> createState() =>
      _ModalServicoOnboardingState();
}

class _ModalServicoOnboardingState extends State<_ModalServicoOnboarding> {
  late final _nome = TextEditingController(text: widget.servico.nome);
  late final _preco = TextEditingController(
    text: widget.servico.preco.toStringAsFixed(2).replaceAll('.', ','),
  );
  late final _duracao =
      TextEditingController(text: '${widget.servico.duracaoMinutos}');
  late String? _foto = widget.servico.fotoUrl;
  String? _erro;

  @override
  void dispose() {
    _nome.dispose();
    _preco.dispose();
    _duracao.dispose();
    super.dispose();
  }

  void _salvar() {
    final nome = _nome.text.trim();
    final preco = double.tryParse(
      _preco.text.trim().replaceAll('R\$', '').replaceAll(',', '.'),
    );
    final duracao = int.tryParse(_duracao.text.trim());
    if (nome.isEmpty) {
      setState(() => _erro = 'Informe o nome do serviço.');
      return;
    }
    if (preco == null || preco <= 0) {
      setState(() => _erro = 'Informe um preço válido, maior que zero.');
      return;
    }
    if (duracao == null || duracao < 5 || duracao > 480) {
      setState(
        () => _erro = 'Informe a duração em minutos (de 5 a 480).',
      );
      return;
    }
    Navigator.of(context).pop(
      widget.servico.copyWith(
        nome: nome,
        preco: preco,
        duracaoMinutos: duracao,
        fotoUrl: _foto,
        limparFoto: _foto == null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ModalRente(
      titulo: widget.novo ? 'Novo serviço' : 'Editar serviço',
      rotuloPrincipal: 'Salvar serviço',
      onPrincipal: _salvar,
      conteudo: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _nome,
            autofocus: widget.novo,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Nome do serviço',
              prefixIcon: Icon(Icons.content_cut),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _preco,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'Preço (R\$)',
                    prefixIcon: Icon(Icons.payments),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: TextField(
                  controller: _duracao,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Duração (min)',
                    prefixIcon: Icon(Icons.schedule),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          const Text(
            'Foto do serviço',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: AppSpacing.sm),
          SeletorFoto(
            fotoAtual: _foto,
            rotulo: 'foto do serviço',
            altura: 140,
            larguraMaxima: 512,
            onMudou: (foto) => _foto = foto,
          ),
          if (_erro != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(_erro!, style: const TextStyle(color: AppColors.erro)),
          ],
        ],
      ),
    );
  }
}
