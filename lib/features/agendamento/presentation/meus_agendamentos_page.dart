import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app_state.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/design_system/widgets.dart';
import '../../../core/env.dart';
import '../../../data/models.dart';
import '../../auth/domain/auth_repository.dart';
import '../../exportacao/data/baixar_arquivo.dart';
import '../../exportacao/domain/exportacao_csv.dart';
import '../../auth/presentation/login_page.dart';
import '../../lembretes/data/notificacoes_locais.dart';
import '../../lembretes/domain/lembretes.dart';
import '../../lembretes/presentation/cartao_lembretes.dart';
import '../domain/agenda.dart';
import 'agendar_page.dart';

/// Agendamentos do cliente. Logado (conta opcional, feature 19),
/// mostra os vinculados à conta em qualquer aparelho; sem conta,
/// os guardados neste aparelho (ids locais + nome/WhatsApp).

/// Agendamentos do cliente neste aparelho/conta: logado, os da
/// conta + os deste aparelho + sem conta com o WhatsApp dele;
/// sem conta, os guardados aqui. Usado em Meus agendamentos, no
/// aviso da home e no banner da página da barbearia.
List<(Barbearia, Agendamento)> agendamentosDoCliente(AppCubit cubit) {
  final repo = cubit.repo;
  final usuario = cubit.state.usuario;
  final nome = cubit.state.clienteNome;
  final telefone = cubit.state.clienteTelefone;
  final idsLocais = cubit.state.agendamentosLocaisIds;
  final itens = <(Barbearia, Agendamento)>[];
  final vistos = <String>{};
  for (final b in repo.barbearias()) {
    for (final a in repo.agendamentos(b.id)) {
      // Ocupação pública (sem cliente) nunca é "meu".
      if (a.clienteNome.isEmpty) continue;
      final bool ehMeu;
      if (usuario != null) {
        // Logado: a conta, o que foi feito neste aparelho e o
        // agendamento ainda sem conta com o WhatsApp informado
        // (manual do dono, por exemplo, quando ele está no
        // cache). Nome sozinho não mostra agendamento alheio.
        final digitos = digitosTelefone(telefone ?? usuario.telefone ?? '');
        ehMeu = a.clienteUid == usuario.id ||
            idsLocais.contains(a.id) ||
            (a.clienteUid == null &&
                digitos.length >= 10 &&
                a.clienteTelefoneDigitos == digitos);
      } else {
        ehMeu = idsLocais.contains(a.id) ||
            (telefone != null &&
                digitosTelefone(telefone).length >= 10 &&
                a.clienteTelefoneDigitos == digitosTelefone(telefone)) ||
            (nome != null && a.clienteNome == nome) ||
            (nome == null && a.clienteNome == 'Você (demo)');
      }
      if (ehMeu && vistos.add(a.id)) itens.add((b, a));
    }
  }
  itens.sort((x, y) => x.$2.inicio.compareTo(y.$2.inicio));
  return itens;
}

/// Atendimentos terminados ainda sem avaliação do cliente.
/// É o que a home e a página da barbearia destacam para o
/// cliente não precisar caçar onde avaliar.
List<(Barbearia, Agendamento)> pendentesDeAvaliacao(
  AppCubit cubit, {
  String? barbeariaId,
}) {
  return agendamentosDoCliente(cubit)
      .where((i) =>
          (barbeariaId == null || i.$1.id == barbeariaId) &&
          podeAvaliar(i.$2) &&
          cubit.repo.avaliacaoDoAgendamento(i.$2.id) == null)
      .toList()
    ..sort((x, y) => y.$2.inicio.compareTo(x.$2.inicio));
}

class MeusAgendamentosPage extends StatelessWidget {
  const MeusAgendamentosPage({super.key});

  @override
  Widget build(BuildContext context) {
    final cubit = context.watch<AppCubit>();
    final usuario = cubit.state.usuario;

    final itens = agendamentosDoCliente(cubit);

    // Leitura rápida: próximo em destaque, futuros agrupados por
    // data, anteriores apagados e cancelados fora do caminho.
    final agora = DateTime.now();
    bool ehFuturo(Agendamento a) => a.ocupaHorario && !a.fim.isBefore(agora);
    final futuros = itens.where((i) => ehFuturo(i.$2)).toList();
    final anteriores = itens
        .where((i) =>
            i.$2.status != StatusAgendamento.cancelado && !ehFuturo(i.$2))
        .toList()
      ..sort((x, y) => y.$2.inicio.compareTo(x.$2.inicio));
    final cancelados = itens
        .where((i) => i.$2.status == StatusAgendamento.cancelado)
        .toList()
      ..sort((x, y) => y.$2.inicio.compareTo(x.$2.inicio));
    final proximo = futuros.primeiroOuNulo;

    // Futuros além do próximo, agrupados: Hoje, Amanhã, Esta
    // semana e depois pela data.
    final grupos = <String, List<(Barbearia, Agendamento)>>{};
    for (final item in futuros.skip(1)) {
      grupos
          .putIfAbsent(_cabecalhoGrupo(item.$2.inicio, agora), () => [])
          .add(item);
    }

    final mostrarConta = usuario == null || usuario.ehCliente;

    // Atendimentos terminados ainda sem avaliação vão para o
    // TOPO, com botão direto: avaliar não pode ficar escondido
    // em Anteriores no fim da lista (feedback do João).
    final pendentes = pendentesDeAvaliacao(cubit);
    final idsPendentes = pendentes.map((i) => i.$2.id).toSet();
    final anterioresSemPendentes =
        anteriores.where((i) => !idsPendentes.contains(i.$2.id)).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Meus agendamentos'),
        actions: [SeloAmbiente(isProd: Env.isProd, label: Env.label)],
      ),
      body: ConteudoCentral(
        child: ListView(
          padding: paddingPagina(context),
          children: [
            if (pendentes.isNotEmpty) ...[
              const _TituloSecao('Avalie seu atendimento'),
              for (final (barbearia, ag) in pendentes)
                _CartaoAvaliar(barbearia: barbearia, agendamento: ag),
              const SizedBox(height: AppSpacing.md),
            ],
            if (proximo != null) ...[
              _CartaoProximo(
                barbearia: proximo.$1,
                agendamento: proximo.$2,
                agora: agora,
              ),
              const SizedBox(height: AppSpacing.md),
            ],
            if (futuros.isNotEmpty) ...[
              CartaoLembretes(
                key: const ValueKey('lembretes'),
                agendamentos: [for (final i in futuros) i.$2],
                papel: PapelDestinatario.cliente,
              ),
              const SizedBox(height: AppSpacing.md),
            ],
            if (mostrarConta) ...[
              _CartaoConta(key: const ValueKey('conta'), usuario: usuario),
              const SizedBox(height: AppSpacing.md),
            ],
            if (usuario != null) ...[
              const _CartaoBuscarWhatsApp(key: ValueKey('buscar-whatsapp')),
              const SizedBox(height: AppSpacing.md),
            ],
            if (itens.isEmpty)
              Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.event_note,
                      size: 56,
                      color: AppColors.dourado,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    const Text(
                      'Nenhum agendamento ainda',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: AppSpacing.xs),
                    Text(
                      usuario == null
                          ? 'Quando você agendar neste aparelho, aparece '
                              'aqui. Agendou em outro aparelho ou no '
                              'balcão? Entre na sua conta e busque pelo '
                              'WhatsApp para ver o histórico e avaliar.'
                          : 'Quando você agendar, aparece aqui. Agendou '
                              'sem conta ou no balcão? Busque pelo '
                              'WhatsApp acima para trazer o histórico '
                              'e avaliar.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppColors.cinza),
                    ),
                  ],
                ),
              ),
            for (final grupo in grupos.entries) ...[
              _TituloSecao(grupo.key),
              for (final (barbearia, ag) in grupo.value)
                _CartaoAgendamento(
                  barbearia: barbearia,
                  agendamento: ag,
                  mostrarData: grupo.key == 'Esta semana',
                ),
            ],
            if (anterioresSemPendentes.isNotEmpty) ...[
              const _TituloSecao('Anteriores'),
              for (final (barbearia, ag) in anterioresSemPendentes)
                _CartaoAgendamento(
                  barbearia: barbearia,
                  agendamento: ag,
                  mostrarData: true,
                  apagado: true,
                ),
            ],
            if (cancelados.isNotEmpty) ...[
              const _TituloSecao('Cancelados'),
              for (final (barbearia, ag) in cancelados)
                _CartaoAgendamento(
                  barbearia: barbearia,
                  agendamento: ag,
                  mostrarData: true,
                  apagado: true,
                ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Entrada da conta opcional do cliente: visitante pode entrar/
/// criar conta; cliente logado vê o nome e pode sair. Dono logado
/// não precisa do cartão aqui.
class _CartaoConta extends StatelessWidget {
  const _CartaoConta({super.key, required this.usuario});

  final Usuario? usuario;

  @override
  Widget build(BuildContext context) {
    final cubit = context.watch<AppCubit>();
    if (usuario == null) {
      return Card(
        child: ListTile(
          leading: const Icon(Icons.person, color: AppColors.ambar),
          title: const Text('Entrar'),
          subtitle: const Text(
            'Guarde seu histórico, avalie atendimentos e veja tudo '
            'em qualquer aparelho.',
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => const LoginPage(comoCliente: true),
            ),
          ),
        ),
      );
    }
    if (!usuario!.ehCliente) return const SizedBox.shrink();
    final repo = cubit.repo;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                AvatarRente(nome: usuario!.nome),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Olá, ${usuario!.nome}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Text(usuario!.email),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: () => cubit.sair(),
                  child: const Text('Sair'),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            OutlinedButton.icon(
              icon: const Icon(Icons.download),
              label: const Text('Exportar meus dados (CSV)'),
              onPressed: () async {
                final agendamentos = repo.agendamentosDoCliente(usuario!.id);
                final avaliacoes = [
                  for (final b in repo.barbearias())
                    ...repo.avaliacoes(b.id).where((a) =>
                        agendamentos.any((ag) => ag.id == a.agendamentoId)),
                ];
                final ok = await baixarArquivo(
                  'rente-meus-dados.csv',
                  csvDadosCliente(
                    nome: usuario!.nome,
                    email: usuario!.email,
                    telefone: usuario!.telefone,
                    agendamentos: agendamentos,
                    nomeBarbeariaPorId: {
                      for (final b in repo.barbearias()) b.id: b.nome,
                    },
                    nomeServicoPorId: {
                      for (final b in repo.barbearias())
                        for (final servico in repo.servicos(b.id))
                          servico.id: servico.nome,
                    },
                    avaliacoes: avaliacoes,
                  ),
                );
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        ok
                            ? 'Arquivo rente-meus-dados.csv baixado.'
                            : 'Download indisponível aqui.',
                      ),
                    ),
                  );
                }
              },
            ),
            const SizedBox(height: AppSpacing.sm),
            OutlinedButton.icon(
              icon: const Icon(Icons.delete_forever, color: AppColors.erro),
              label: const Text(
                'Excluir minha conta',
                style: TextStyle(color: AppColors.erro),
              ),
              onPressed: () async {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (_) => ModalRente(
                    titulo: 'Excluir minha conta',
                    rotuloPrincipal: 'Excluir conta',
                    principalPerigoso: true,
                    onPrincipal: () => Navigator.of(context).pop(true),
                    conteudo: const Text(
                      'Apaga sua conta e seus dados pessoais. '
                      'Agendamentos futuros são cancelados; o '
                      'histórico fica anônimo, sem seu nome nem '
                      'WhatsApp, e avaliações perdem seu nome. '
                      'Não tem volta.',
                    ),
                  ),
                );
                if (ok != true || !context.mounted) return;
                try {
                  await cubit.excluirContaCliente();
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Conta excluída.')),
                    );
                  }
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Não foi possível: $e')),
                    );
                  }
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// Agendamento feito sem conta em outro aparelho ou lançado pelo
/// dono no balcão não tem vínculo com a conta: o cliente informa
/// o WhatsApp usado ao agendar e o histórico é vinculado, para
/// aparecer em Anteriores e poder avaliar (feature 35).
class _CartaoBuscarWhatsApp extends StatefulWidget {
  const _CartaoBuscarWhatsApp({super.key});

  @override
  State<_CartaoBuscarWhatsApp> createState() => _CartaoBuscarWhatsAppState();
}

class _CartaoBuscarWhatsAppState extends State<_CartaoBuscarWhatsApp> {
  final _telefone = TextEditingController();
  bool _buscando = false;
  String? _mensagem;

  @override
  void dispose() {
    _telefone.dispose();
    super.dispose();
  }

  Future<void> _buscar() async {
    setState(() {
      _buscando = true;
      _mensagem = null;
    });
    try {
      final encontrados =
          await context.read<AppCubit>().buscarPorWhatsApp(_telefone.text);
      if (!mounted) return;
      setState(() {
        _buscando = false;
        _mensagem = encontrados == 0
            ? 'Nenhum agendamento novo com esse WhatsApp. Confira o '
                'número usado ao agendar.'
            : encontrados == 1
                ? '1 agendamento trazido para sua conta.'
                : '$encontrados agendamentos trazidos para sua conta.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _buscando = false;
        _mensagem = e is StateError
            ? e.message
            : 'Não foi possível buscar. Tente de novo.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Row(
              children: [
                Icon(Icons.search, color: AppColors.ambar),
                SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    'Não achou um agendamento?',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            const Text(
              'Agendou sem conta, em outro aparelho ou no balcão? '
              'Informe o WhatsApp usado ao agendar para trazer o '
              'histórico e avaliar.',
              style: TextStyle(color: AppColors.cinza),
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _telefone,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'WhatsApp com DDD',
                      prefixIcon: Icon(Icons.phone),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                FilledButton(
                  // Tema usa largura total; dentro da Row precisa
                  // de largura própria.
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(96, 54),
                  ),
                  onPressed: _buscando ? null : _buscar,
                  child: Text(_buscando ? 'Buscando...' : 'Buscar'),
                ),
              ],
            ),
            if (_mensagem != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(_mensagem!),
            ],
          ],
        ),
      ),
    );
  }
}

/// Atendimento já passado (ou concluído) pode ser avaliado;
/// futuro confirmado mantém remarcar/cancelar.
bool podeAvaliar(Agendamento ag) =>
    ag.status == StatusAgendamento.concluido ||
    ((ag.status == StatusAgendamento.confirmado ||
            ag.status == StatusAgendamento.compareceu) &&
        ag.fim.isBefore(DateTime.now()));

DateTime _dia(DateTime d) => DateTime(d.year, d.month, d.day);

int _diasAte(DateTime d, DateTime agora) =>
    _dia(d).difference(_dia(agora)).inDays;

String _capitalizar(String s) =>
    s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}';

/// "Hoje", "Amanhã" ou a data por extenso ("sábado, 3 de jan").
String _rotuloRelativo(DateTime d, DateTime agora) {
  final dias = _diasAte(d, agora);
  if (dias == 0) return 'Hoje';
  if (dias == 1) return 'Amanhã';
  return _capitalizar(formatarDataLonga(d));
}

String _cabecalhoGrupo(DateTime d, DateTime agora) {
  final dias = _diasAte(d, agora);
  if (dias <= 0) return 'Hoje';
  if (dias == 1) return 'Amanhã';
  if (dias <= 7) return 'Esta semana';
  return _capitalizar(formatarDataLonga(d));
}

class _TituloSecao extends StatelessWidget {
  const _TituloSecao(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(
        top: AppSpacing.md,
        bottom: AppSpacing.sm,
      ),
      child: Text(
        texto,
        style: const TextStyle(
          color: AppColors.cinza,
          fontSize: 13,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.1,
        ),
      ),
    );
  }
}

/// Remarcar/cancelar um agendamento futuro, respeitando a
/// antecedência configurada pela barbearia.
void _acaoFuturo(
  BuildContext context, {
  required Barbearia barbearia,
  required Agendamento agendamento,
  required String acao,
}) {
  final cubit = context.read<AppCubit>();
  if (!podeCancelar(agendamento: agendamento, barbearia: barbearia)) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Cancelamento até '
          '${barbearia.antecedenciaCancelamentoHoras}h antes.',
        ),
      ),
    );
    return;
  }
  cubit.repo.cancelarAgendamento(agendamento.id);
  cancelarNotificacoesLocais(agendamento.id);
  cubit.recarregar();
  if (acao == 'remarcar') {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AgendarPage(
          barbeariaId: barbearia.id,
          servicoInicialId: agendamento.servicoId,
        ),
      ),
    );
  }
}

class _MenuFuturo extends StatelessWidget {
  const _MenuFuturo({required this.barbearia, required this.agendamento});

  final Barbearia barbearia;
  final Agendamento agendamento;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      tooltip: 'Remarcar ou cancelar',
      onSelected: (acao) => _acaoFuturo(
        context,
        barbearia: barbearia,
        agendamento: agendamento,
        acao: acao,
      ),
      itemBuilder: (_) => const [
        PopupMenuItem(value: 'remarcar', child: Text('Remarcar')),
        PopupMenuItem(value: 'cancelar', child: Text('Cancelar')),
      ],
    );
  }
}

/// Atendimento terminado aguardando avaliação, em destaque no
/// topo de Meus agendamentos: serviço, barbearia, barbeiro e
/// botão grande que abre a avaliação na hora.
class _CartaoAvaliar extends StatelessWidget {
  const _CartaoAvaliar({required this.barbearia, required this.agendamento});

  final Barbearia barbearia;
  final Agendamento agendamento;

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<AppCubit>().repo;
    final servico = repo
        .servicos(barbearia.id)
        .where((s) => s.id == agendamento.servicoId)
        .primeiroOuNulo;
    final barbeiro = repo
        .barbeiros(barbearia.id)
        .where((b) => b.id == agendamento.barbeiroId)
        .primeiroOuNulo;
    return Card(
      key: ValueKey('avaliar-${agendamento.id}'),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        side: const BorderSide(color: AppColors.dourado, width: 1.6),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.star, color: AppColors.ambar),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    'Como foi seu ${servico?.nome ?? 'atendimento'}?',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              '${barbearia.nome}'
              '${barbeiro == null ? '' : ' · com ${barbeiro.nome}'}'
              ' · ${formatarData(agendamento.inicio)} '
              'às ${formatarHora(agendamento.inicio)}',
              style: const TextStyle(color: AppColors.cinza),
            ),
            const SizedBox(height: AppSpacing.md),
            FilledButton.icon(
              icon: const Icon(Icons.star_border),
              label: const Text('Avaliar agora'),
              onPressed: () => mostrarModalAvaliacao(
                context,
                barbearia: barbearia,
                agendamento: agendamento,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Rodapé de avaliação: nota já dada ou botão Avaliar.
class _RodapeAvaliacao extends StatelessWidget {
  const _RodapeAvaliacao({
    required this.barbearia,
    required this.agendamento,
    required this.nomeBarbeiro,
  });

  final Barbearia barbearia;
  final Agendamento agendamento;
  final String? nomeBarbeiro;

  @override
  Widget build(BuildContext context) {
    final cubit = context.watch<AppCubit>();
    final avaliacao = cubit.repo.avaliacaoDoAgendamento(agendamento.id);
    if (avaliacao != null) {
      return Padding(
        padding: const EdgeInsets.only(top: AppSpacing.sm),
        child: Text(
          'Sua avaliação: ★ ${avaliacao.notaBarbearia} barbearia'
          ' · ★ ${avaliacao.notaBarbeiro} ${nomeBarbeiro ?? 'barbeiro'}',
          style: const TextStyle(
            color: AppColors.ambar,
            fontWeight: FontWeight.w700,
          ),
        ),
      );
    }
    if (!podeAvaliar(agendamento)) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.sm),
      child: FilledButton.icon(
        icon: const Icon(Icons.star_border),
        label: const Text('Avaliar atendimento'),
        onPressed: () => mostrarModalAvaliacao(
          context,
          barbearia: barbearia,
          agendamento: agendamento,
        ),
      ),
    );
  }
}

/// O próximo agendamento, em destaque no topo: selo, data
/// relativa, horário grande e ações visíveis.
class _CartaoProximo extends StatelessWidget {
  const _CartaoProximo({
    required this.barbearia,
    required this.agendamento,
    required this.agora,
  });

  final Barbearia barbearia;
  final Agendamento agendamento;
  final DateTime agora;

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<AppCubit>().repo;
    final ag = agendamento;
    final servico = repo
        .servicos(barbearia.id)
        .where((s) => s.id == ag.servicoId)
        .primeiroOuNulo;
    final barbeiro = repo
        .barbeiros(barbearia.id)
        .where((b) => b.id == ag.barbeiroId)
        .primeiroOuNulo;
    final relativo = _rotuloRelativo(ag.inicio, agora);
    final dataLonga = _capitalizar(formatarDataLonga(ag.inicio));

    return Card(
      key: const ValueKey('proximo-agendamento'),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        side: const BorderSide(color: AppColors.dourado, width: 1.6),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: AppSpacing.xs,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.dourado,
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                  ),
                  child: const Text(
                    'PRÓXIMO',
                    style: TextStyle(
                      color: AppColors.grafite,
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.1,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    relativo == dataLonga
                        ? dataLonga
                        : '$relativo · $dataLonga',
                    style: const TextStyle(
                      color: AppColors.ambar,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Text(
                  formatarHora(ag.inicio),
                  style: Theme.of(context).textTheme.displayMedium,
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        servico?.nome ?? 'Serviço',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        '${barbearia.nome}'
                        '${barbeiro == null ? '' : ' · com ${barbeiro.nome}'}',
                        style: const TextStyle(color: AppColors.cinza),
                      ),
                    ],
                  ),
                ),
                AvatarRente(
                  nome: barbearia.nome,
                  fotoUrl: barbearia.fotoUrl,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _acaoFuturo(
                      context,
                      barbearia: barbearia,
                      agendamento: ag,
                      acao: 'remarcar',
                    ),
                    child: const Text('Remarcar'),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: TextButton(
                    onPressed: () => _acaoFuturo(
                      context,
                      barbearia: barbearia,
                      agendamento: ag,
                      acao: 'cancelar',
                    ),
                    child: const Text(
                      'Cancelar',
                      style: TextStyle(color: AppColors.erro),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Item escaneável da lista: horário à esquerda, serviço e
/// barbearia/barbeiro ao lado. Anteriores e cancelados vêm
/// apagados; cancelado é riscado e rotulado.
class _CartaoAgendamento extends StatelessWidget {
  const _CartaoAgendamento({
    required this.barbearia,
    required this.agendamento,
    this.mostrarData = false,
    this.apagado = false,
  });

  final Barbearia barbearia;
  final Agendamento agendamento;
  final bool mostrarData;
  final bool apagado;

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<AppCubit>().repo;
    final ag = agendamento;
    final servico = repo
        .servicos(barbearia.id)
        .where((s) => s.id == ag.servicoId)
        .primeiroOuNulo;
    final barbeiro = repo
        .barbeiros(barbearia.id)
        .where((b) => b.id == ag.barbeiroId)
        .primeiroOuNulo;
    final futuro = ag.ocupaHorario && !ag.fim.isBefore(DateTime.now());
    final cancelado = ag.status == StatusAgendamento.cancelado;
    // Anterior aguardando avaliação não fica apagado: é a ação
    // que o cliente veio fazer aqui.
    final aguardandoAvaliacao =
        podeAvaliar(ag) && repo.avaliacaoDoAgendamento(ag.id) == null;
    final apagadoEfetivo = apagado && !aguardandoAvaliacao;

    final cartao = Card(
      key: ValueKey('agendamento-${ag.id}'),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 76,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        formatarHora(ag.inicio),
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: apagadoEfetivo
                              ? AppColors.cinza
                              : AppColors.dourado,
                        ),
                      ),
                      if (mostrarData)
                        Text(
                          formatarData(ag.inicio),
                          style: const TextStyle(
                            color: AppColors.cinza,
                            fontSize: 12,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        servico?.nome ?? 'Serviço',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          decoration:
                              cancelado ? TextDecoration.lineThrough : null,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        '${barbearia.nome}'
                        '${barbeiro == null ? '' : ' · com ${barbeiro.nome}'}'
                        '${ag.status == StatusAgendamento.falta ? ' · faltou' : ''}',
                        style: const TextStyle(color: AppColors.cinza),
                      ),
                      if (cancelado)
                        const Padding(
                          padding: EdgeInsets.only(top: AppSpacing.xs),
                          child: Text(
                            'Cancelado',
                            style: TextStyle(
                              color: AppColors.erro,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                if (futuro) _MenuFuturo(barbearia: barbearia, agendamento: ag),
              ],
            ),
            _RodapeAvaliacao(
              barbearia: barbearia,
              agendamento: ag,
              nomeBarbeiro: barbeiro?.nome,
            ),
          ],
        ),
      ),
    );

    return apagadoEfetivo ? Opacity(opacity: 0.65, child: cartao) : cartao;
  }
}

/// Modal de avaliação: estrelas da barbearia e do barbeiro,
/// comentário opcional. Uma por agendamento.
Future<void> mostrarModalAvaliacao(
  BuildContext context, {
  required Barbearia barbearia,
  required Agendamento agendamento,
}) async {
  final cubit = context.read<AppCubit>();
  final barbeiro = cubit.repo
      .barbeiros(barbearia.id)
      .where((b) => b.id == agendamento.barbeiroId)
      .primeiroOuNulo;
  final enviada = await showDialog<bool>(
    context: context,
    builder: (_) => _ModalAvaliacao(
      barbearia: barbearia,
      agendamento: agendamento,
      nomeBarbeiro: barbeiro?.nome ?? 'Barbeiro',
    ),
  );
  if (enviada == true && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Avaliação enviada. Obrigado!')),
    );
  }
}

class _ModalAvaliacao extends StatefulWidget {
  const _ModalAvaliacao({
    required this.barbearia,
    required this.agendamento,
    required this.nomeBarbeiro,
  });

  final Barbearia barbearia;
  final Agendamento agendamento;
  final String nomeBarbeiro;

  @override
  State<_ModalAvaliacao> createState() => _ModalAvaliacaoState();
}

class _ModalAvaliacaoState extends State<_ModalAvaliacao> {
  final _comentario = TextEditingController();
  int _notaBarbearia = 0;
  int _notaBarbeiro = 0;
  String? _erro;
  bool _enviando = false;

  @override
  void dispose() {
    _comentario.dispose();
    super.dispose();
  }

  Future<void> _enviar() async {
    if (_notaBarbearia == 0 || _notaBarbeiro == 0) {
      setState(
        () => _erro = 'Dê uma nota para a barbearia e para o barbeiro.',
      );
      return;
    }
    setState(() {
      _enviando = true;
      _erro = null;
    });
    final cubit = context.read<AppCubit>();
    try {
      await cubit.repo.criarAvaliacao(
        agendamento: widget.agendamento,
        notaBarbearia: _notaBarbearia,
        notaBarbeiro: _notaBarbeiro,
        comentario: _comentario.text,
      );
      cubit.recarregar();
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _enviando = false;
          _erro = e is StateError
              ? e.message
              : 'Não foi possível enviar. Tente de novo.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ModalRente(
      titulo: 'Avaliar atendimento',
      rotuloPrincipal: _enviando ? 'Enviando...' : 'Enviar avaliação',
      onPrincipal: _enviando ? null : _enviar,
      conteudo: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.barbearia.nome,
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          EstrelasAvaliacao(
            rotulo: 'barbearia',
            nota: _notaBarbearia,
            onNota: (n) => setState(() => _notaBarbearia = n),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            widget.nomeBarbeiro,
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          EstrelasAvaliacao(
            rotulo: 'barbeiro',
            nota: _notaBarbeiro,
            onNota: (n) => setState(() => _notaBarbeiro = n),
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _comentario,
            maxLength: 280,
            maxLines: 2,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Comentário (opcional)',
              prefixIcon: Icon(Icons.rate_review),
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
