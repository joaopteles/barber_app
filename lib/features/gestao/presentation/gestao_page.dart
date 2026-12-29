import 'package:flutter/material.dart';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../app_state.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/design_system/widgets.dart';
import '../../../core/env.dart';
import '../../../data/models.dart';
import '../../../data/repositorio.dart';
import '../../barbearias/presentation/barbearia_page.dart';

/// Área do dono: painel do dia, link da barbearia e gestão.
class GestaoPage extends StatefulWidget {
  const GestaoPage({super.key});

  @override
  State<GestaoPage> createState() => _GestaoPageState();
}

class _GestaoPageState extends State<GestaoPage> {
  int _aba = 0;

  @override
  Widget build(BuildContext context) {
    final cubit = context.watch<AppCubit>();
    final repo = cubit.repo;
    final usuario = cubit.state.usuario;
    // Sem fallback para barbearia demo: conta sem vínculo não pode
    // gerenciar (nem tentar excluir itens de) outra barbearia —
    // as regras do Firestore negam e parecia bug de exclusão.
    final barbearia = repo
        .barbearias()
        .where((b) => b.id == usuario?.barbeariaId)
        .primeiroOuNulo;
    if (barbearia == null) {
      return const _SemBarbeariaPage();
    }

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SeloArea.barbearia(),
            Text(
              barbearia.nome.toUpperCase(),
              style: const TextStyle(fontSize: 18),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.person),
            tooltip: 'Ver como cliente (área do cliente)',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => BarbeariaPage(slug: barbearia.slug),
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.visibility),
            tooltip: 'Ver página pública',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => BarbeariaPage(slug: barbearia.slug),
              ),
            ),
          ),
        ],
      ),
      body: ConteudoCentral(
        child: Column(
          children: [
            SeloAmbiente(isProd: Env.isProd, label: Env.label),
            Expanded(
              child: switch (_aba) {
                0 => _PainelDia(barbearia: barbearia),
                1 => _MeuLink(barbearia: barbearia),
                _ => _Gestao(barbearia: barbearia),
              },
            ),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _aba,
        onDestinationSelected: (i) => setState(() => _aba = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.today),
            label: 'Hoje',
          ),
          NavigationDestination(
            icon: Icon(Icons.link),
            label: 'Meu link',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings),
            label: 'Gestão',
          ),
        ],
      ),
    );
  }
}

class _PainelDia extends StatelessWidget {
  const _PainelDia({required this.barbearia});
  final Barbearia barbearia;

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<AppCubit>().repo;
    final equipe = repo.barbeiros(barbearia.id);
    final servicos = repo.servicos(barbearia.id);
    final agora = DateTime.now();
    final doDia = repo
        .agendamentos(barbearia.id)
        .where((a) =>
            a.inicio.year == agora.year &&
            a.inicio.month == agora.month &&
            a.inicio.day == agora.day &&
            a.status == StatusAgendamento.confirmado)
        .toList();
    final faturamento = doDia.fold<double>(0, (soma, a) {
      final s = servicos.where((x) => x.id == a.servicoId).primeiroOuNulo;
      return soma + (s?.preco ?? 0);
    });
    final proximo = doDia.where((a) => a.inicio.isAfter(agora)).primeiroOuNulo;

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        Text(
          'PAINEL DO DIA',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        Text(
          formatarDataLonga(agora),
          style: const TextStyle(color: AppColors.cinza),
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: [
            Expanded(
              child: _CartaoNumero(
                rotulo: 'Faturamento previsto',
                valor: formatarPreco(faturamento),
                icone: Icons.payments,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: _CartaoNumero(
                rotulo: 'Atendimentos hoje',
                valor: '${doDia.length}',
                icone: Icons.event_note,
              ),
            ),
          ],
        ),
        if (proximo != null) ...[
          const SecaoTitulo('Próximo cliente'),
          Card(
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: AppColors.dourado.withValues(alpha: 0.18),
                child: Text(
                  formatarHora(proximo.inicio),
                  style: const TextStyle(
                    color: AppColors.ambar,
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                  ),
                ),
              ),
              title: Text(
                proximo.clienteNome,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                '${servicos.where((s) => s.id == proximo.servicoId).primeiroOuNulo?.nome ?? ''}'
                ' com ${equipe.where((b) => b.id == proximo.barbeiroId).primeiroOuNulo?.nome ?? ''}'
                '${proximo.clienteTelefone.isEmpty ? '' : ' · ${proximo.clienteTelefone}'}',
              ),
            ),
          ),
        ],
        const SecaoTitulo('Agenda por barbeiro'),
        if (doDia.isEmpty)
          const Card(
            child: ListTile(
              leading: Icon(Icons.event_busy, color: AppColors.cinza),
              title: Text('Nenhum agendamento hoje'),
              subtitle: Text('Compartilhe seu link para encher a agenda.'),
            ),
          ),
        for (final barbeiro in equipe) ...[
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.sm, bottom: 6),
            child: Row(
              children: [
                AvatarNavalha(
                  nome: barbeiro.nome,
                  fotoUrl: barbeiro.fotoUrl,
                  tamanho: 36,
                ),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  barbeiro.nome,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                const Spacer(),
                Text(
                  formatarPreco(doDia
                      .where((a) => a.barbeiroId == barbeiro.id)
                      .fold<double>(0, (soma, a) {
                    final s = servicos
                        .where((x) => x.id == a.servicoId)
                        .primeiroOuNulo;
                    return soma + (s?.preco ?? 0);
                  })),
                  style: const TextStyle(
                    color: AppColors.ambar,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          if (doDia.where((a) => a.barbeiroId == barbeiro.id).isEmpty)
            const Text(
              'Sem atendimentos hoje.',
              style: TextStyle(color: AppColors.cinza),
            ),
          for (final a in doDia.where((a) => a.barbeiroId == barbeiro.id))
            Card(
              child: ListTile(
                leading: Text(
                  formatarHora(a.inicio),
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                title: Text(a.clienteNome),
                subtitle: Text(
                  '${servicos.where((s) => s.id == a.servicoId).primeiroOuNulo?.nome ?? ''}'
                  '${a.manual ? ' · manual' : ''}',
                ),
                trailing: Text(
                  formatarPreco(servicos
                          .where((s) => s.id == a.servicoId)
                          .primeiroOuNulo
                          ?.preco ??
                      0),
                  style: const TextStyle(color: AppColors.ambar),
                ),
              ),
            ),
        ],
        const SizedBox(height: AppSpacing.xl),
      ],
    );
  }
}

class _CartaoNumero extends StatelessWidget {
  const _CartaoNumero({
    required this.rotulo,
    required this.valor,
    required this.icone,
  });

  final String rotulo;
  final String valor;
  final IconData icone;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icone, color: AppColors.ambar),
            const SizedBox(height: AppSpacing.sm),
            Text(
              valor,
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w900,
              ),
            ),
            Text(rotulo, style: const TextStyle(color: AppColors.cinza)),
          ],
        ),
      ),
    );
  }
}

class _MeuLink extends StatelessWidget {
  const _MeuLink({required this.barbearia});
  final Barbearia barbearia;

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<AppCubit>().repo;
    final total = repo
        .agendamentos(barbearia.id)
        .where((a) => a.status == StatusAgendamento.confirmado)
        .length;
    final link = barbearia.linkPublico;

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        Text(
          'MEU LINK',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const Text(
          'Divulgue no WhatsApp, no Instagram e na porta da '
          'barbearia. O cliente cai direto na sua página e agenda '
          'sem baixar nada.',
          style: TextStyle(color: AppColors.cinza),
        ),
        const SizedBox(height: AppSpacing.lg),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                  child: QrImageView(
                    data: link,
                    size: 200,
                    backgroundColor: Colors.white,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  barbearia.linkPublico,
                  style: const TextStyle(
                    color: AppColors.ambar,
                    fontWeight: FontWeight.w800,
                    fontSize: 18,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                FilledButton.icon(
                  icon: const Icon(Icons.copy),
                  label: const Text('Copiar link'),
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: link));
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Link copiado! É só colar e divulgar.'),
                        ),
                      );
                    }
                  },
                ),
                const SizedBox(height: AppSpacing.sm),
                OutlinedButton.icon(
                  icon: const Icon(Icons.visibility),
                  label: const Text('Ver como o cliente vê'),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => BarbeariaPage(slug: barbearia.slug),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SecaoTitulo('Resultado do link'),
        Row(
          children: [
            Expanded(
              child: _CartaoNumero(
                rotulo: 'Agendamentos confirmados',
                valor: '$total',
                icone: Icons.event_available,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: _CartaoNumero(
                rotulo: 'Nota da barbearia',
                valor: barbearia.nota > 0
                    ? '★ ${formatarNota(barbearia.nota)}'
                    : '—',
                icone: Icons.star,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xl),
      ],
    );
  }
}

class _Gestao extends StatelessWidget {
  const _Gestao({required this.barbearia});
  final Barbearia barbearia;

  int _futuros(BuildContext context, {String? barbeiroId, String? servicoId}) {
    final repo = context.read<AppCubit>().repo;
    final agora = DateTime.now();
    return repo
        .agendamentos(barbearia.id)
        .where((a) =>
            a.status == StatusAgendamento.confirmado &&
            a.inicio.isAfter(agora) &&
            (barbeiroId == null || a.barbeiroId == barbeiroId) &&
            (servicoId == null || a.servicoId == servicoId))
        .length;
  }

  Future<void> _confirmarExcluir(
    BuildContext context, {
    required String titulo,
    required String nome,
    required int futuros,
    required Future<void> Function() excluir,
  }) async {
    final cubit = context.read<AppCubit>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => ModalNavalha(
        titulo: titulo,
        rotuloPrincipal: 'Excluir',
        principalPerigoso: true,
        onPrincipal: () => Navigator.of(context).pop(true),
        conteudo: Text(
          futuros > 0
              ? 'Excluir "$nome"? Atenção: há $futuros agendamento(s) '
                  'futuro(s) ligado(s) a este item. Eles continuam no '
                  'histórico, mas o item some da página do cliente e '
                  'não poderá ser escolhido em novos agendamentos.'
              : 'Excluir "$nome"? Ele some da página do cliente e '
                  'não poderá ser escolhido em novos agendamentos.',
        ),
      ),
    );
    if (ok == true) {
      try {
        await excluir();
        cubit.recarregar();
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('"$nome" excluído.')),
          );
        }
      } catch (e) {
        cubit.recarregar();
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(e is StateError
                  ? e.message
                  : 'Não foi possível excluir "$nome". Tente de novo.'),
            ),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.watch<AppCubit>();
    final repo = cubit.repo;
    final equipe = repo.barbeiros(barbearia.id);
    final servicos = repo.servicos(barbearia.id);

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        Text(
          'GESTÃO',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: AppSpacing.md),
        Card(
          child: ListTile(
            leading:
                const Icon(Icons.workspace_premium, color: AppColors.ambar),
            title: Text(
              'Plano Navalha: '
              '${formatarPreco(precoAssinatura(totalBarbeiros: equipe.length))}/mês',
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            subtitle: Text(
              'Status: ${barbearia.statusAssinatura.name} · '
              '${equipe.length} barbeiro(s). Base R\$ 39,90 + '
              'R\$ 14,90 por barbeiro adicional. Assinatura inativa '
              'bloqueia o uso, sem apagar os dados.',
            ),
          ),
        ),
        const SecaoTitulo('Equipe'),
        GradeResponsiva(filhos: [
          for (final b in equipe)
            Card(
              child: ListTile(
                leading: AvatarNavalha(nome: b.nome, fotoUrl: b.fotoUrl),
                title: Text(b.nome),
                subtitle: Text(
                  '${b.papel == Papel.dono ? 'Dono' : 'Barbeiro'} · '
                  'comissão ${b.comissaoPercentual}%'
                  '${b.nota > 0 ? ' · ★ ${formatarNota(b.nota)}' : ''}'
                  ' · toque para editar/foto',
                ),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline, color: AppColors.erro),
                  tooltip: 'Excluir ${b.nome}',
                  onPressed: () => _confirmarExcluir(
                    context,
                    titulo: 'Excluir barbeiro',
                    nome: b.nome,
                    futuros: _futuros(context, barbeiroId: b.id),
                    excluir: () => repo.excluirBarbeiro(b.id),
                  ),
                ),
                onTap: () async {
                  final editado = await showDialog<Barbeiro>(
                    context: context,
                    builder: (_) => _ModalBarbeiro(barbeiro: b),
                  );
                  if (editado != null) {
                    repo.salvarBarbeiro(editado);
                    cubit.recarregar();
                  }
                },
              ),
            ),
        ]),
        OutlinedButton.icon(
          icon: const Icon(Icons.person_add),
          label: const Text('Adicionar barbeiro'),
          onPressed: () async {
            final novo = await showDialog<Barbeiro>(
              context: context,
              builder: (_) => _ModalBarbeiro(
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
              repo.adicionarBarbeiro(
                barbearia.id,
                novo.nome.trim(),
                fotoUrl: novo.fotoUrl,
              );
              cubit.recarregar();
            }
          },
        ),
        const SecaoTitulo('Serviços'),
        GradeResponsiva(filhos: [
          for (final s in servicos)
            Card(
              child: ListTile(
                leading: const Icon(Icons.content_cut, color: AppColors.ambar),
                title: Text(s.nome),
                subtitle: Text(
                  '${s.duracaoMinutos} min · ${formatarPreco(s.preco)}'
                  ' · toque para editar nome, preço e duração',
                ),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline, color: AppColors.erro),
                  tooltip: 'Excluir ${s.nome}',
                  onPressed: () => _confirmarExcluir(
                    context,
                    titulo: 'Excluir serviço',
                    nome: s.nome,
                    futuros: _futuros(context, servicoId: s.id),
                    excluir: () => repo.excluirServico(s.id),
                  ),
                ),
                onTap: () async {
                  final editado = await showDialog<Servico>(
                    context: context,
                    builder: (_) => _ModalServico(servico: s),
                  );
                  if (editado != null) {
                    repo.salvarServico(editado);
                    cubit.recarregar();
                  }
                },
              ),
            ),
        ]),
        OutlinedButton.icon(
          icon: const Icon(Icons.add),
          label: const Text('Adicionar serviço'),
          onPressed: () async {
            final novo = await showDialog<Servico>(
              context: context,
              builder: (_) => _ModalServico(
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
              repo.salvarServico(novo);
              cubit.recarregar();
            }
          },
        ),
        const SecaoTitulo('Regra de cancelamento'),
        Card(
          child: ListTile(
            leading: const Icon(Icons.timer, color: AppColors.ambar),
            title: Text(
              'Cliente pode cancelar até '
              '${barbearia.antecedenciaCancelamentoHoras}h antes',
            ),
            subtitle: const Text('Toque para alterar (0 a 72 horas).'),
            onTap: () async {
              final horas = await showDialog<int>(
                context: context,
                builder: (_) => _ModalCancelamento(
                  atual: barbearia.antecedenciaCancelamentoHoras,
                ),
              );
              if (horas != null) {
                repo.atualizarBarbearia(
                  barbearia.copyWith(antecedenciaCancelamentoHoras: horas),
                );
                cubit.recarregar();
              }
            },
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        OutlinedButton.icon(
          icon: const Icon(Icons.logout),
          label: const Text('Sair da conta'),
          onPressed: () async {
            await cubit.sair();
            if (context.mounted) Navigator.of(context).pop();
          },
        ),
        const SizedBox(height: AppSpacing.xl),
      ],
    );
  }
}

/// Cadastro/edição de serviço: nome + preço + duração juntos,
/// num modal só, com validação.
class _ModalServico extends StatefulWidget {
  const _ModalServico({required this.servico, this.novo = false});
  final Servico servico;
  final bool novo;

  @override
  State<_ModalServico> createState() => _ModalServicoState();
}

class _ModalServicoState extends State<_ModalServico> {
  late final _nome = TextEditingController(text: widget.servico.nome);
  late final _preco = TextEditingController(
    text: widget.servico.preco.toStringAsFixed(2).replaceAll('.', ','),
  );
  late final _duracao =
      TextEditingController(text: '${widget.servico.duracaoMinutos}');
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
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ModalNavalha(
      titulo: widget.novo ? 'Novo serviço' : 'Editar serviço',
      rotuloPrincipal: 'Salvar serviço',
      onPrincipal: _salvar,
      conteudo: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _nome,
            autofocus: true,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Nome do serviço',
              hintText: 'Ex.: Corte + Barba',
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
                    hintText: 'Ex.: 45,00',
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
                    hintText: 'Ex.: 40',
                    prefixIcon: Icon(Icons.schedule),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          const Text(
            'A duração define quanto tempo o serviço ocupa na agenda '
            'e quais horários livres o cliente vê.',
            style: TextStyle(color: AppColors.cinza),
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

/// Cadastro/edição de barbeiro com foto: escolher imagem do
/// aparelho (redimensionada, guardada como data URL) ou colar URL.
/// Sem foto, o avatar mostra as iniciais.
class _ModalBarbeiro extends StatefulWidget {
  const _ModalBarbeiro({required this.barbeiro, this.novo = false});
  final Barbeiro barbeiro;
  final bool novo;

  @override
  State<_ModalBarbeiro> createState() => _ModalBarbeiroState();
}

class _ModalBarbeiroState extends State<_ModalBarbeiro> {
  late final _nome = TextEditingController(text: widget.barbeiro.nome);
  late final _url = TextEditingController(
    text: (widget.barbeiro.fotoUrl ?? '').startsWith('data:')
        ? ''
        : (widget.barbeiro.fotoUrl ?? ''),
  );
  String? _fotoDataUrl;
  bool _semFoto = false;
  String? _erro;

  String? get _fotoAtual {
    if (_semFoto) return null;
    if (_fotoDataUrl != null) return _fotoDataUrl;
    final url = _url.text.trim();
    if (url.isNotEmpty) return url;
    final atual = widget.barbeiro.fotoUrl;
    return (atual != null && atual.startsWith('data:')) ? atual : null;
  }

  @override
  void dispose() {
    _nome.dispose();
    _url.dispose();
    super.dispose();
  }

  Future<void> _escolherFoto() async {
    final arquivo = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 512,
      maxHeight: 512,
      imageQuality: 72,
    );
    if (arquivo == null) return;
    final bytes = await arquivo.readAsBytes();
    if (!mounted) return;
    setState(() {
      _fotoDataUrl = 'data:image/jpeg;base64,${base64Encode(bytes)}';
      _semFoto = false;
      _url.clear();
    });
  }

  void _salvar() {
    final nome = _nome.text.trim();
    if (nome.isEmpty) {
      setState(() => _erro = 'Informe o nome do barbeiro.');
      return;
    }
    final foto = _fotoAtual;
    Navigator.of(context).pop(
      widget.barbeiro.copyWith(
        nome: nome,
        fotoUrl: foto,
        limparFoto: foto == null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ModalNavalha(
      titulo: widget.novo ? 'Novo barbeiro' : 'Editar barbeiro',
      rotuloPrincipal: 'Salvar barbeiro',
      onPrincipal: _salvar,
      conteudo: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AvatarNavalha(
            nome: _nome.text.trim().isEmpty ? '?' : _nome.text.trim(),
            fotoUrl: _fotoAtual,
            tamanho: 96,
          ),
          const SizedBox(height: AppSpacing.md),
          OutlinedButton.icon(
            icon: const Icon(Icons.photo_library),
            label: const Text('Escolher foto'),
            onPressed: _escolherFoto,
          ),
          if (_fotoAtual != null)
            TextButton(
              onPressed: () => setState(() {
                _semFoto = true;
                _fotoDataUrl = null;
                _url.clear();
              }),
              child: const Text('Remover foto (usar iniciais)'),
            ),
          const SizedBox(height: AppSpacing.sm),
          TextField(
            controller: _url,
            keyboardType: TextInputType.url,
            decoration: const InputDecoration(
              labelText: 'Ou cole a URL da foto',
              hintText: 'https://…',
              prefixIcon: Icon(Icons.link),
            ),
            onChanged: (_) => setState(() => _semFoto = false),
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _nome,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Nome do barbeiro',
              prefixIcon: Icon(Icons.person),
            ),
            onChanged: (_) => setState(() {}),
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

class _ModalCancelamento extends StatefulWidget {
  const _ModalCancelamento({required this.atual});
  final int atual;

  @override
  State<_ModalCancelamento> createState() => _ModalCancelamentoState();
}

class _ModalCancelamentoState extends State<_ModalCancelamento> {
  late final _horas = TextEditingController(text: '${widget.atual}');
  String? _erro;

  @override
  void dispose() {
    _horas.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ModalNavalha(
      titulo: 'Antecedência de cancelamento',
      rotuloPrincipal: 'Salvar regra',
      onPrincipal: () {
        final horas = int.tryParse(_horas.text.trim());
        if (horas == null || horas < 0 || horas > 72) {
          setState(() => _erro = 'Informe um número de 0 a 72 horas.');
          return;
        }
        Navigator.of(context).pop(horas);
      },
      conteudo: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _horas,
            autofocus: true,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Horas mínimas antes do horário',
              prefixIcon: Icon(Icons.timer),
            ),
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


/// Conta autenticada sem barbearia vinculada: cria a dela aqui,
/// em vez de cair na barbearia de demonstração.
class _SemBarbeariaPage extends StatefulWidget {
  const _SemBarbeariaPage();

  @override
  State<_SemBarbeariaPage> createState() => _SemBarbeariaPageState();
}

class _SemBarbeariaPageState extends State<_SemBarbeariaPage> {
  final _nome = TextEditingController();
  bool _salvando = false;

  @override
  void dispose() {
    _nome.dispose();
    super.dispose();
  }

  Future<void> _criar() async {
    final nome = _nome.text.trim();
    if (nome.isEmpty) return;
    setState(() => _salvando = true);
    try {
      await context.read<AppCubit>().criarMinhaBarbearia(nome);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Não foi possível criar sua barbearia.')),
        );
      }
    } finally {
      if (mounted) setState(() => _salvando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final usuario = context.watch<AppCubit>().state.usuario;
    return Scaffold(
      appBar: AppBar(title: const SeloArea.barbearia()),
      body: ConteudoCentral(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            SeloAmbiente(isProd: Env.isProd, label: Env.label),
            const SizedBox(height: AppSpacing.lg),
            Text(
              'SUA CONTA AINDA NÃO TEM BARBEARIA',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              usuario == null
                  ? 'Faça login como barbearia para gerenciar sua agenda.'
                  : 'Você entrou como ${usuario.email}, mas essa conta '
                      'ainda não está vinculada a uma barbearia. Crie a '
                      'sua para gerenciar equipe, serviços e agenda — '
                      'a barbearia de demonstração não é sua.',
              style: const TextStyle(color: AppColors.cinza),
            ),
            if (usuario != null) ...[
              const SizedBox(height: AppSpacing.lg),
              TextField(
                controller: _nome,
                decoration: const InputDecoration(
                  labelText: 'Nome da sua barbearia',
                ),
                onSubmitted: (_) => _criar(),
              ),
              const SizedBox(height: AppSpacing.md),
              FilledButton(
                onPressed: _salvando ? null : _criar,
                child: Text(
                    _salvando ? 'Criando...' : 'Criar minha barbearia'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
