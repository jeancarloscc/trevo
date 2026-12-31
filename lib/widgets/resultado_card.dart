import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../config/app_theme.dart';
import '../models/jogo_loteria.dart';
import '../models/premiacao.dart';
import 'dezena_ball.dart';

/// Área rolável com largura máxima, comum ao resultado e ao seu skeleton.
class ScrollablePage extends StatelessWidget {
  final List<Widget> children;

  const ScrollablePage({super.key, required this.children});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      // Permite o overscroll mesmo quando o conteúdo cabe na tela — sem
      // isso o pull-to-refresh não dispara em resultados curtos.
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(
        horizontal: Spacing.lg,
        vertical: Spacing.xl,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        ),
      ),
    );
  }
}

/// Apresenta o resultado de um concurso: número e data, dezenas sorteadas,
/// status de acúmulo, estimativa do próximo concurso e premiações.
class ResultadoCard extends StatelessWidget {
  /// Resultado a ser exibido.
  final JogoLoteria jogo;

  /// Cor oficial da modalidade.
  final Color cor;

  const ResultadoCard({super.key, required this.jogo, required this.cor});

  /// Formata um valor numérico como moeda brasileira (R$ 1.234,56).
  String _formatarReais(double valor) {
    final formatador = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');
    return formatador.format(valor);
  }

  String _formatarGanhadores(int ganhadores) {
    if (ganhadores == 0) return 'Sem ganhadores';
    if (ganhadores == 1) return '1 ganhador';
    return '${NumberFormat.decimalPattern('pt_BR').format(ganhadores)} '
        'ganhadores';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ScrollablePage(
      children: [
        _buildCabecalho(theme),
        const SizedBox(height: Spacing.lg),
        _buildDezenas(theme),
        // Concursos antigos vêm da API sem data nem estimativa do próximo.
        if (jogo.dataProximoConcurso.isNotEmpty) ...[
          const SizedBox(height: Spacing.lg),
          _buildProximoConcurso(theme),
        ],
        if (jogo.premiacoes.isNotEmpty) ...[
          const SizedBox(height: Spacing.xl),
          _buildPremiacoes(theme),
        ],
      ],
    );
  }

  /// Número do concurso, data e status do prêmio principal.
  Widget _buildCabecalho(ThemeData theme) {
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: Spacing.md,
      runSpacing: Spacing.md,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Concurso ${jogo.concurso}',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
                fontFeatures: tabularFigures,
              ),
            ),
            Text(jogo.data, style: _metadataStyle(theme)),
          ],
        ),
        // Right after a draw the numbers may come before the prizes; until
        // then, "not accumulated" does not mean that someone won.
        if (jogo.acumulou || jogo.premiacoes.any((p) => p.ganhadores > 0))
          _buildStatusAcumulo(theme),
      ],
    );
  }

  /// Badge que indica se o prêmio acumulou ou se houve ganhadores.
  Widget _buildStatusAcumulo(ThemeData theme) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: Spacing.md,
        vertical: Spacing.sm,
      ),
      decoration: ShapeDecoration(
        color: theme.colorScheme.surface,
        shape: StadiumBorder(
          side: BorderSide(color: theme.colorScheme.outlineVariant),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            jogo.acumulou
                ? Icons.trending_up_rounded
                : Icons.emoji_events_outlined,
            size: 16,
            color: accentFor(cor, theme.colorScheme),
          ),
          const SizedBox(width: Spacing.sm),
          Flexible(
            child: Text(
              jogo.acumulou ? 'Acumulou' : 'Teve ganhador',
              style: theme.textTheme.labelLarge?.copyWith(
                color: theme.colorScheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDezenas(ThemeData theme) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: Spacing.lg,
          vertical: Spacing.xl,
        ),
        child: jogo.dezenas.isEmpty
            ? Text(
                'As dezenas deste concurso ainda não foram divulgadas.',
                textAlign: TextAlign.center,
                style: _metadataStyle(theme),
              )
            : LayoutBuilder(
                builder: (context, constraints) => Center(
                  child: SizedBox(
                    width: _gridWidth(constraints.maxWidth),
                    child: Wrap(
                      spacing: Spacing.sm,
                      runSpacing: Spacing.md,
                      children: [
                        for (final d in jogo.dezenas)
                          DezenaBall(numero: d, cor: cor),
                      ],
                    ),
                  ),
                ),
              ),
      ),
    );
  }

  /// Width that yields full rows: 5 per row for Quina (5), Lotofácil (15) and
  /// Lotomania (20); 6, or 3 on narrow screens, for Mega-Sena.
  double _gridWidth(double available) {
    double widthOf(int columns) =>
        columns * DezenaBall.size + (columns - 1) * Spacing.sm;

    final options = jogo.dezenas.length % 5 == 0 ? [5, 4] : [6, 3];
    return widthOf(
      options.firstWhere(
        (columns) => widthOf(columns) <= available,
        orElse: () => 3,
      ),
    );
  }

  /// Cartão com as informações e o valor estimado do próximo concurso.
  Widget _buildProximoConcurso(ThemeData theme) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(Spacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildSectionTitle(theme, 'Próximo concurso'),
            Text(
              'Concurso ${jogo.proximoConcurso} · ${jogo.dataProximoConcurso}',
              style: _metadataStyle(theme),
            ),
            const SizedBox(height: Spacing.lg),
            Text('Prêmio estimado', style: _metadataStyle(theme)),
            // Shrinks billion-range prizes instead of breaking the line.
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                _formatarReais(jogo.valorEstimadoProximoConcurso),
                style: theme.textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  fontFeatures: tabularFigures,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Lista das faixas de premiação do concurso.
  Widget _buildPremiacoes(ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildSectionTitle(theme, 'Premiações'),
        const SizedBox(height: Spacing.sm),
        for (final (i, p) in jogo.premiacoes.indexed) ...[
          if (i > 0) const Divider(),
          _buildFaixa(theme, p),
        ],
      ],
    );
  }

  Widget _buildFaixa(ThemeData theme, Premiacao p) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Spacing.md),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(p.descricao, style: theme.textTheme.bodyLarge),
                Text(
                  _formatarGanhadores(p.ganhadores),
                  style: _metadataStyle(theme),
                ),
              ],
            ),
          ),
          if (p.ganhadores > 0 || p.valorPremio > 0) ...[
            const SizedBox(width: Spacing.md),
            Expanded(
              child: Text(
                _formatarReais(p.valorPremio),
                textAlign: TextAlign.end,
                style: theme.textTheme.bodyLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                  fontFeatures: tabularFigures,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSectionTitle(ThemeData theme, String text) {
    return Text(
      text,
      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
    );
  }

  TextStyle? _metadataStyle(ThemeData theme) {
    return theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
      fontFeatures: tabularFigures,
    );
  }
}
