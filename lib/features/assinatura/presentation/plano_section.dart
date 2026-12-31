import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app_state.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/design_system/widgets.dart';
import '../../../data/models.dart';
import '../../exportacao/data/baixar_arquivo.dart';
import '../../exportacao/domain/exportacao_csv.dart';
import '../domain/assinatura.dart';

/// Plano Rente nos Ajustes da gestão (features 11+26+27):
/// preço final pelo nº de barbeiros, estado com datas, assinar/
/// pagar pelo link externo do provedor (quando houver) e
/// cancelar no app em dois toques, sem fidelidade nem multa.
class PlanoRenteSection extends StatelessWidget {
  const PlanoRenteSection({super.key, required this.barbearia});

  final Barbearia barbearia;

  @override
  Widget build(BuildContext context) {
    final cubit = context.watch<AppCubit>();
    final equipe = cubit.repo.barbeiros(barbearia.id);
    final preco = precoAssinatura(totalBarbeiros: equipe.length);
    final status = barbearia.statusEfetivo();
    final urlPagamento =
        urlPagamentoAssinatura(barbearia, totalBarbeiros: equipe.length);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.workspace_premium, color: AppColors.ambar),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    'Plano Rente: ${formatarPreco(preco)}/mês',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
                Chip(label: Text(rotuloAssinatura(status))),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(descricaoAssinatura(barbearia)),
            Text(
              '${formatarPreco(AssinaturaConfig.precoBase)} com 1 barbeiro'
              '${equipe.length > 1 ? ' + ${formatarPreco(AssinaturaConfig.precoBarbeiroAdicional)} x ${equipe.length - 1} barbeiro(s) adicional(is)' : ''}'
              ' · preço final, sem fidelidade',
              style: const TextStyle(color: AppColors.cinza),
            ),
            if (barbearia.emCarencia || barbearia.bloqueada) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                barbearia.bloqueada
                    ? 'Agendamento novo pausado. Sua agenda continua '
                        'visível e você pode exportar os dados.'
                    : 'Regularize para não pausar o agendamento novo.',
                style: const TextStyle(
                  color: AppColors.erro,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            FilledButton.icon(
              icon: const Icon(Icons.payments),
              label: Text(
                status == StatusAssinatura.ativa
                    ? 'Pagar próxima mensalidade'
                    : 'Assinar / pagar',
              ),
              onPressed: () async {
                if (urlPagamento == null) {
                  await showDialog<void>(
                    context: context,
                    builder: (_) => ModalRente(
                      titulo: 'Pagamento online em breve',
                      rotuloPrincipal: 'Entendi',
                      onPrincipal: () => Navigator.of(context).pop(),
                      conteudo: const Text(
                        'Ainda não há cobrança automática: nenhum cartão '
                        'é pedido aqui e nada é cobrado. Quando o '
                        'pagamento automático no cartão entrar, este botão '
                        'abre o link do provedor e o plano destrava '
                        'na hora da confirmação.',
                      ),
                    ),
                  );
                  return;
                }
                await launchUrl(
                  urlPagamento,
                  mode: LaunchMode.externalApplication,
                );
              },
            ),
            if (!barbearia.assinaturaCancelada) ...[
              const SizedBox(height: AppSpacing.sm),
              OutlinedButton.icon(
                icon: const Icon(Icons.cancel_outlined),
                label: const Text('Cancelar assinatura'),
                onPressed: () async {
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (_) => ModalRente(
                      titulo: 'Cancelar assinatura',
                      rotuloPrincipal: 'Cancelar assinatura',
                      principalPerigoso: true,
                      onPrincipal: () => Navigator.of(context).pop(true),
                      conteudo: Text(
                        'Sem multa e sem fidelidade. '
                        '${descricaoAssinatura(barbearia)}. '
                        'Nenhuma cobrança nova depois disso, e seus '
                        'dados continuam aqui para exportar.',
                      ),
                    ),
                  );
                  if (ok == true && context.mounted) {
                    try {
                      await cubit.cancelarAssinatura();
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Assinatura cancelada.'),
                          ),
                        );
                      }
                    } catch (e) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Não foi possível: $e')),
                        );
                      }
                    }
                  }
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Exportação de dados da barbearia em CSV (feature 28):
/// funciona sempre, inclusive com assinatura pausada.
class ExportarDadosSection extends StatelessWidget {
  const ExportarDadosSection({super.key, required this.barbearia});

  final Barbearia barbearia;

  Future<void> _baixar(
    BuildContext context,
    String nome,
    String conteudo,
  ) async {
    final ok = await baixarArquivo(nome, conteudo);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ok ? 'Arquivo $nome baixado.' : 'Download indisponível aqui.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<AppCubit>().repo;
    final agendamentos = repo.agendamentos(barbearia.id);
    final equipe = repo.barbeiros(barbearia.id);
    final servicos = repo.servicos(barbearia.id);
    final agora = DateTime.now();
    final slug = barbearia.slug.isEmpty ? barbearia.id : barbearia.slug;

    Widget botao(String rotulo, String arquivo, String Function() gerar) {
      return OutlinedButton.icon(
        icon: const Icon(Icons.download),
        label: Text(rotulo),
        onPressed: () => _baixar(context, arquivo, gerar()),
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Seus dados são seus: baixe quando quiser, mesmo com '
              'a assinatura pausada.',
            ),
            const SizedBox(height: AppSpacing.sm),
            botao('Clientes (CSV)', 'rente-$slug-clientes.csv',
                () => csvClientes(agendamentos)),
            const SizedBox(height: AppSpacing.sm),
            botao(
              'Agendamentos e histórico (CSV)',
              'rente-$slug-agendamentos.csv',
              () => csvAgendamentos(
                agendamentos: agendamentos,
                equipe: equipe,
                servicos: servicos,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            botao(
              'Comissões do mês (CSV)',
              'rente-$slug-comissoes.csv',
              () => csvComissoes(
                equipe: equipe,
                agendamentos: agendamentos,
                servicos: servicos,
                inicio: DateTime(agora.year, agora.month),
                fim: DateTime(agora.year, agora.month + 1),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            botao(
              'Avaliações (CSV)',
              'rente-$slug-avaliacoes.csv',
              () => csvAvaliacoes(repo.avaliacoes(barbearia.id), equipe),
            ),
          ],
        ),
      ),
    );
  }
}

/// Exclusão da barbearia e da conta do dono (LGPD), com
/// confirmação forte digitando EXCLUIR.
class ExcluirBarbeariaSection extends StatefulWidget {
  const ExcluirBarbeariaSection({super.key, required this.barbearia});

  final Barbearia barbearia;

  @override
  State<ExcluirBarbeariaSection> createState() =>
      _ExcluirBarbeariaSectionState();
}

class _ExcluirBarbeariaSectionState extends State<ExcluirBarbeariaSection> {
  bool _excluindo = false;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Apaga a barbearia, equipe, serviços, agendamentos, '
              'avaliações e sua conta. Não tem volta — exporte os '
              'dados antes se quiser guardar.',
            ),
            const SizedBox(height: AppSpacing.sm),
            OutlinedButton.icon(
              icon: const Icon(Icons.delete_forever, color: AppColors.erro),
              label: const Text(
                'Excluir barbearia e minha conta',
                style: TextStyle(color: AppColors.erro),
              ),
              onPressed: _excluindo
                  ? null
                  : () async {
                      final cubit = context.read<AppCubit>();
                      final ok = await showDialog<bool>(
                        context: context,
                        builder: (_) => const _ModalExcluirBarbearia(),
                      );
                      if (ok != true || !context.mounted) return;
                      setState(() => _excluindo = true);
                      try {
                        await cubit.excluirBarbeariaEConta();
                        if (context.mounted) {
                          Navigator.of(context)
                              .popUntil((rota) => rota.isFirst);
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Barbearia e conta excluídas.'),
                            ),
                          );
                        }
                      } catch (e) {
                        if (context.mounted) {
                          setState(() => _excluindo = false);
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

class _ModalExcluirBarbearia extends StatefulWidget {
  const _ModalExcluirBarbearia();

  @override
  State<_ModalExcluirBarbearia> createState() => _ModalExcluirBarbeariaState();
}

class _ModalExcluirBarbeariaState extends State<_ModalExcluirBarbearia> {
  final _texto = TextEditingController();

  @override
  Widget build(BuildContext context) {
    return ModalRente(
      titulo: 'Excluir barbearia e conta',
      rotuloPrincipal: 'Excluir tudo',
      principalPerigoso: true,
      onPrincipal: _texto.text.trim().toUpperCase() == 'EXCLUIR'
          ? () => Navigator.of(context).pop(true)
          : null,
      conteudo: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Isso apaga a barbearia, a agenda, o histórico, as '
            'avaliações e a sua conta de login. Não tem volta.',
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _texto,
            decoration: const InputDecoration(
              labelText: 'Digite EXCLUIR para confirmar',
            ),
            onChanged: (_) => setState(() {}),
          ),
        ],
      ),
    );
  }
}
