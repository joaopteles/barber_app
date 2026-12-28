import 'package:flutter/material.dart';

import 'tokens.dart';

String formatarPreco(double valor) =>
    'R\$ ${valor.toStringAsFixed(2).replaceAll('.', ',')}';

String formatarHora(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

const _dias = ['seg', 'ter', 'qua', 'qui', 'sex', 'sáb', 'dom'];
const _meses = [
  'jan', 'fev', 'mar', 'abr', 'mai', 'jun',
  'jul', 'ago', 'set', 'out', 'nov', 'dez',
];

String formatarData(DateTime d) =>
    '${_dias[d.weekday - 1]}, ${d.day} de ${_meses[d.month - 1]}';

/// Avatar com iniciais (foto da barbearia/barbeiro entra com o Firebase Storage).
class AvatarIniciais extends StatelessWidget {
  const AvatarIniciais({super.key, required this.nome, this.tamanho = 48});
  final String nome;
  final double tamanho;

  @override
  Widget build(BuildContext context) {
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

class SecaoTitulo extends StatelessWidget {
  const SecaoTitulo(this.texto, {super.key});
  final String texto;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(
        top: AppSpacing.lg,
        bottom: AppSpacing.sm,
      ),
      child: Text(texto, style: Theme.of(context).textTheme.titleLarge),
    );
  }
}
