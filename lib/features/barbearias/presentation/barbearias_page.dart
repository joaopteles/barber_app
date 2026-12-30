import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app_state.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/design_system/widgets.dart';
import '../../../core/env.dart';
import '../../../data/models.dart';
import '../data/localizacao.dart';
import '../domain/proximidade.dart';
import 'barbearia_page.dart';

/// Lista pública de barbearias (feature 21): é para cá que o
/// "Sou cliente" da home leva. Busca por nome/cidade e botão
/// "Perto de mim" ordenando pela distância aproximada quando a
/// barbearia tem coordenadas cadastradas. Tocar abre a página da
/// barbearia, igual ao link compartilhável. O mapa abre no
/// OpenStreetMap (sem chave/billing); mapa embutido fica no
/// roadmap — ver docs/roadmap.md, feature 21.
class BarbeariasPage extends StatefulWidget {
  const BarbeariasPage({super.key, this.obterLocalizacao});

  /// Injetável nos testes; no app é a Geolocation API do navegador.
  final Future<Coordenadas?> Function()? obterLocalizacao;

  @override
  State<BarbeariasPage> createState() => _BarbeariasPageState();
}

class _BarbeariasPageState extends State<BarbeariasPage> {
  final _busca = TextEditingController();
  Coordenadas? _minhaLocalizacao;
  bool _buscandoLocalizacao = false;
  String? _erroLocalizacao;

  @override
  void dispose() {
    _busca.dispose();
    super.dispose();
  }

  Future<void> _pertoDeMim() async {
    setState(() {
      _buscandoLocalizacao = true;
      _erroLocalizacao = null;
    });
    final coordenadas =
        await (widget.obterLocalizacao ?? obterLocalizacaoAtual)();
    if (!mounted) return;
    setState(() {
      _buscandoLocalizacao = false;
      _minhaLocalizacao = coordenadas;
      _erroLocalizacao = coordenadas == null
          ? 'Não foi possível obter sua localização. '
              'Confira a permissão do navegador.'
          : null;
    });
  }

  void _abrirBarbearia(Barbearia barbearia) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => BarbeariaPage(
          slug: barbearia.slug.isEmpty ? barbearia.id : barbearia.slug,
        ),
      ),
    );
  }

  Future<void> _abrirMapa(Barbearia barbearia) async {
    final ok = await launchUrl(
      linkMapaBarbearia(barbearia),
      mode: LaunchMode.externalApplication,
    );
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Não foi possível abrir o mapa.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<AppCubit>().repo;
    final listadas = filtrarEOrdenarBarbearias(
      repo.barbearias(),
      busca: _busca.text,
      minhaLocalizacao: _minhaLocalizacao,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('BARBEARIAS'),
        actions: [SeloAmbiente(isProd: Env.isProd, label: Env.label)],
      ),
      body: ConteudoCentral(
        child: ListView(
          padding: paddingPagina(context),
          children: [
            TextField(
              controller: _busca,
              textInputAction: TextInputAction.search,
              decoration: const InputDecoration(
                labelText: 'Buscar barbearia',
                hintText: 'Nome, bairro ou cidade',
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Expanded(
                  child: _minhaLocalizacao == null
                      ? OutlinedButton.icon(
                          icon: _buscandoLocalizacao
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child:
                                      CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(Icons.my_location),
                          label: Text(
                            _buscandoLocalizacao
                                ? 'Localizando...'
                                : 'Perto de mim',
                          ),
                          onPressed: _buscandoLocalizacao ? null : _pertoDeMim,
                        )
                      : OutlinedButton.icon(
                          icon: const Icon(Icons.my_location,
                              color: AppColors.ambar),
                          label: const Text('Ordenado por distância'),
                          onPressed: () =>
                              setState(() => _minhaLocalizacao = null),
                        ),
                ),
              ],
            ),
            if (_erroLocalizacao != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                _erroLocalizacao!,
                style: const TextStyle(color: AppColors.erro),
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            if (listadas.isEmpty)
              const Card(
                child: ListTile(
                  leading: Icon(Icons.search_off, color: AppColors.cinza),
                  title: Text('Nenhuma barbearia encontrada'),
                  subtitle: Text('Tente outro nome, bairro ou cidade.'),
                ),
              )
            else
              GradeResponsiva(
                minLargura: 300,
                filhos: [
                  for (final listada in listadas)
                    _CartaoBarbearia(
                      listada: listada,
                      resumo: resumoBarbearia(
                        repo.avaliacoes(listada.barbearia.id),
                      ),
                      onTap: () => _abrirBarbearia(listada.barbearia),
                      onMapa: () => _abrirMapa(listada.barbearia),
                    ),
                ],
              ),
            const SizedBox(height: AppSpacing.xl),
          ],
        ),
      ),
    );
  }
}

class _CartaoBarbearia extends StatelessWidget {
  const _CartaoBarbearia({
    required this.listada,
    required this.resumo,
    required this.onTap,
    required this.onMapa,
  });

  final BarbeariaListada listada;
  final ResumoAvaliacoes resumo;
  final VoidCallback onTap;
  final VoidCallback onMapa;

  @override
  Widget build(BuildContext context) {
    final barbearia = listada.barbearia;
    final endereco = barbearia.endereco.isNotEmpty
        ? barbearia.endereco
        : [
            if (barbearia.bairro.isNotEmpty) barbearia.bairro,
            if (barbearia.cidade.isNotEmpty) barbearia.cidade,
          ].join(' · ');
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FotoRente(
              url: barbearia.capaUrl ?? barbearia.fotoUrl,
              altura: 140,
              icone: Icons.storefront,
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      AvatarRente(
                        nome: barbearia.nome,
                        fotoUrl: barbearia.fotoUrl,
                        tamanho: 44,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          barbearia.nome,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      if (listada.distanciaKm != null)
                        Chip(
                          avatar: const Icon(Icons.near_me, size: 16),
                          label: Text(
                            formatarDistancia(listada.distanciaKm!),
                          ),
                          visualDensity: VisualDensity.compact,
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                        ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  NotaEstrela(
                    nota: resumo.media,
                    quantidade: resumo.quantidade,
                  ),
                  if (endereco.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.location_on,
                          size: 16,
                          color: AppColors.ambar,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            endereco,
                            style: const TextStyle(color: AppColors.cinza),
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: AppSpacing.md),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          icon: const Icon(Icons.calendar_month),
                          label: const Text('Agendar'),
                          onPressed: onTap,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.map),
                          label: const Text('Mapa'),
                          onPressed: onMapa,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
