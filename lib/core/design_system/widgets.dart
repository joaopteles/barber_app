import 'dart:convert';

import 'package:flutter/material.dart';

import 'tokens.dart';

String formatarPreco(double valor) =>
    'R\$ ${valor.toStringAsFixed(2).replaceAll('.', ',')}';

String formatarHora(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

const _dias = ['seg', 'ter', 'qua', 'qui', 'sex', 'sáb', 'dom'];
const _diasLongos = [
  'segunda',
  'terça',
  'quarta',
  'quinta',
  'sexta',
  'sábado',
  'domingo',
];
const _meses = [
  'jan',
  'fev',
  'mar',
  'abr',
  'mai',
  'jun',
  'jul',
  'ago',
  'set',
  'out',
  'nov',
  'dez',
];

String formatarData(DateTime d) =>
    '${_dias[d.weekday - 1]}, ${d.day} de ${_meses[d.month - 1]}';

String formatarDataLonga(DateTime d) =>
    '${_diasLongos[d.weekday - 1]}, ${d.day} de ${_meses[d.month - 1]}';

String formatarNota(double nota) =>
    nota.toStringAsFixed(1).replaceAll('.', ',');

/// Foto com fallback elegante (gradiente grafite/dourado + ícone),
/// para nunca quebrar a tela se a imagem não carregar.
class FotoNavalha extends StatelessWidget {
  const FotoNavalha({
    super.key,
    required this.url,
    this.altura,
    this.largura,
    this.raio = 0,
    this.icone = Icons.content_cut,
  });

  final String? url;
  final double? altura;
  final double? largura;
  final double raio;
  final IconData icone;

  @override
  Widget build(BuildContext context) {
    final fallback = Container(
      height: altura,
      width: largura,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF2A2415), AppColors.grafiteClaro],
        ),
      ),
      child: Icon(icone, color: AppColors.dourado, size: 40),
    );
    final filho = (url == null || url!.isEmpty)
        ? fallback
        : url!.startsWith('data:image')
            ? Image.memory(
                base64Decode(url!.split(',').last),
                height: altura,
                width: largura,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => fallback,
              )
            : Image.network(
                url!,
                height: altura,
                width: largura,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => fallback,
                loadingBuilder: (_, child, progresso) =>
                    progresso == null ? child : fallback,
              );
    if (raio == 0) return filho;
    return ClipRRect(
      borderRadius: BorderRadius.circular(raio),
      child: filho,
    );
  }
}

/// Avatar do barbeiro/barbearia: foto quando houver, iniciais senão.
class AvatarNavalha extends StatelessWidget {
  const AvatarNavalha({
    super.key,
    required this.nome,
    this.fotoUrl,
    this.tamanho = 52,
  });

  final String nome;
  final String? fotoUrl;
  final double tamanho;

  @override
  Widget build(BuildContext context) {
    if (fotoUrl != null && fotoUrl!.isNotEmpty) {
      return ClipOval(
        child: FotoNavalha(
          url: fotoUrl,
          altura: tamanho,
          largura: tamanho,
          icone: Icons.person,
        ),
      );
    }
    final partes = nome.trim().split(RegExp(r'\s+'));
    final iniciais = partes.take(2).map((p) => p[0].toUpperCase()).join();
    return CircleAvatar(
      radius: tamanho / 2,
      backgroundColor: AppColors.dourado.withValues(alpha: 0.18),
      child: Text(
        iniciais,
        style: TextStyle(
          color: AppColors.ambar,
          fontWeight: FontWeight.w800,
          fontSize: tamanho * 0.36,
        ),
      ),
    );
  }
}

/// Compatibilidade com o nome antigo.
typedef AvatarIniciais = AvatarNavalha;

class SecaoTitulo extends StatelessWidget {
  const SecaoTitulo(this.texto, {super.key, this.acao});
  final String texto;
  final Widget? acao;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(
        top: AppSpacing.lg,
        bottom: AppSpacing.sm,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              texto.toUpperCase(),
              style: Theme.of(context).textTheme.headlineSmall,
            ),
          ),
          if (acao != null) acao!,
        ],
      ),
    );
  }
}

/// Selo "Aberto agora / Fechado" com bolinha colorida.
class SeloAberto extends StatelessWidget {
  const SeloAberto({super.key, required this.aberto});
  final bool aberto;

  @override
  Widget build(BuildContext context) {
    final cor = aberto ? AppColors.sucesso : AppColors.erro;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: cor.withValues(alpha: 0.7)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: cor, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            aberto ? 'Aberto agora' : 'Fechado agora',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

/// Nota com estrela dourada.
class NotaEstrela extends StatelessWidget {
  const NotaEstrela({super.key, required this.nota, this.avaliacoes});
  final double nota;
  final int? avaliacoes;

  @override
  Widget build(BuildContext context) {
    if (nota <= 0) return const SizedBox.shrink();
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.star, color: AppColors.ambar, size: 18),
        const SizedBox(width: 4),
        Text(
          formatarNota(nota),
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        if (avaliacoes != null)
          Text(
            ' ($avaliacoes avaliações)',
            style: const TextStyle(color: AppColors.cinza),
          ),
      ],
    );
  }
}

/// Margem lateral do conteúdo conforme a largura da tela:
/// 16 no celular, crescendo no desktop sem virar faixa vazia —
/// o app ocupa a tela toda no web (pedido do João, 29/12/2026).
double margemPagina(BuildContext context) {
  final largura = MediaQuery.sizeOf(context).width;
  if (largura >= 1440) return 48;
  if (largura >= 1024) return 32;
  if (largura >= 600) return 24;
  return AppSpacing.md;
}

/// Padding padrão das páginas: lateral responsiva (ver
/// [margemPagina]) e respiro vertical confortável no desktop.
EdgeInsets paddingPagina(BuildContext context) {
  final largura = MediaQuery.sizeOf(context).width;
  return EdgeInsets.symmetric(
    horizontal: margemPagina(context),
    vertical: largura >= 1024 ? AppSpacing.lg : AppSpacing.md,
  );
}

/// Contêiner de página em tela cheia: fundos e heróis vão de
/// ponta a ponta em qualquer largura (sem o teto de 1040px que
/// deixava margens vazias no web). O respiro lateral fica no
/// conteúdo interno, via [paddingPagina]/[margemPagina].
class ConteudoCentral extends StatelessWidget {
  const ConteudoCentral({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SizedBox(width: double.infinity, child: child);
  }
}

/// Selo de ambiente: em QA é uma faixa bem visível no topo para
/// ninguém confundir teste com produção; em produção, nada.
class SeloAmbiente extends StatelessWidget {
  const SeloAmbiente({super.key, required this.isProd, this.label = 'QA'});

  final bool isProd;
  final String label;

  @override
  Widget build(BuildContext context) {
    if (isProd) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      color: AppColors.ambar,
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.science, size: 16, color: Colors.black),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              'AMBIENTE $label — dados de teste, não é produção',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.black,
                fontWeight: FontWeight.w900,
                fontSize: 12,
                letterSpacing: 0.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Identificação permanente da área atual (cliente x barbearia),
/// para a pessoa sempre saber onde está.
class SeloArea extends StatelessWidget {
  const SeloArea.cliente({super.key})
      : texto = 'ÁREA DO CLIENTE',
        icone = Icons.person,
        destaque = false;

  const SeloArea.barbearia({super.key})
      : texto = 'PAINEL DA BARBEARIA',
        icone = Icons.storefront,
        destaque = true;

  final String texto;
  final IconData icone;
  final bool destaque;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color:
            destaque ? AppColors.dourado : Colors.black.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.dourado),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icone,
              size: 14, color: destaque ? Colors.black : AppColors.ambar),
          const SizedBox(width: 5),
          Text(
            texto,
            style: TextStyle(
              color: destaque ? Colors.black : Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.8,
            ),
          ),
        ],
      ),
    );
  }
}

/// Modal padrão do Navalha: conteúdo, botão principal em destaque
/// (largura total) e, logo abaixo, Voltar centralizado com área
/// de toque confortável. Usar em TODOS os modais do app.
class ModalNavalha extends StatelessWidget {
  const ModalNavalha({
    super.key,
    required this.titulo,
    required this.conteudo,
    required this.rotuloPrincipal,
    required this.onPrincipal,
    this.rotuloVoltar = 'Voltar',
    this.principalPerigoso = false,
  });

  final String titulo;
  final Widget conteudo;
  final String rotuloPrincipal;
  final VoidCallback? onPrincipal;
  final String rotuloVoltar;
  final bool principalPerigoso;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(titulo),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(child: conteudo),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
      actions: [
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FilledButton(
              style: principalPerigoso
                  ? FilledButton.styleFrom(
                      backgroundColor: AppColors.erro,
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(52),
                    )
                  : FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                    ),
              onPressed: onPrincipal,
              child: Text(
                rotuloPrincipal,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Center(
              child: TextButton(
                style: TextButton.styleFrom(
                  minimumSize: const Size(160, 48),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 32,
                    vertical: 14,
                  ),
                ),
                onPressed: () => Navigator.of(context).pop(),
                child: Text(
                  rotuloVoltar,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Grade responsiva: 1 coluna no celular e até 4 em telas
/// largas, aproveitando a largura toda do web. Nunca cria mais
/// colunas do que itens, para poucos cartões preencherem a tela
/// em vez de encolherem num canto.
class GradeResponsiva extends StatelessWidget {
  const GradeResponsiva(
      {super.key, required this.filhos, this.minLargura = 320});

  final List<Widget> filhos;
  final double minLargura;

  @override
  Widget build(BuildContext context) {
    if (filhos.isEmpty) return const SizedBox.shrink();
    return LayoutBuilder(
      builder: (context, c) {
        const espaco = 16.0;
        var colunas = ((c.maxWidth + espaco) / (minLargura + espaco)).floor();
        if (colunas > 4) colunas = 4;
        if (colunas > filhos.length) colunas = filhos.length;
        if (colunas <= 1) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: filhos,
          );
        }
        final largura = (c.maxWidth - espaco * (colunas - 1)) / colunas;
        return Wrap(
          spacing: espaco,
          runSpacing: 0,
          children: [
            for (final f in filhos) SizedBox(width: largura, child: f),
          ],
        );
      },
    );
  }
}
