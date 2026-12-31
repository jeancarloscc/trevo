import 'package:flutter/material.dart';

import '../config/app_theme.dart';

/// Círculo que exibe uma dezena sorteada, com a borda na cor da modalidade.
class DezenaBall extends StatelessWidget {
  static const double size = 48;

  final String numero;
  final Color cor;

  const DezenaBall({super.key, required this.numero, required this.cor});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(8),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: theme.colorScheme.surface,
        border: Border.all(
          color: accentFor(cor, theme.colorScheme),
          width: 1.5,
        ),
      ),
      // Keeps the number inside the circle with enlarged system fonts.
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          numero,
          style: theme.textTheme.titleMedium?.copyWith(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            fontFeatures: tabularFigures,
          ),
        ),
      ),
    );
  }
}
