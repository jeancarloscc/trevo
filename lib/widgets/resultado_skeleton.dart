import 'package:flutter/material.dart';

import '../config/app_theme.dart';
import 'dezena_ball.dart';
import 'resultado_card.dart';

/// Placeholder com o formato do resultado, exibido durante o carregamento.
class ResultadoSkeleton extends StatefulWidget {
  const ResultadoSkeleton({super.key});

  @override
  State<ResultadoSkeleton> createState() => _ResultadoSkeletonState();
}

class _ResultadoSkeletonState extends State<ResultadoSkeleton>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
    lowerBound: 0.5,
    value: 1,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1;
    } else {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Carregando resultado',
      child: FadeTransition(
        opacity: _controller,
        child: ScrollablePage(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _block(width: 160, height: 24),
                const SizedBox(height: Spacing.sm),
                _block(width: 96, height: 16),
              ],
            ),
            const SizedBox(height: Spacing.lg),
            Card(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: Spacing.lg,
                  vertical: Spacing.xl,
                ),
                child: Wrap(
                  alignment: WrapAlignment.center,
                  spacing: Spacing.sm,
                  runSpacing: Spacing.md,
                  children: [
                    for (var i = 0; i < 5; i++)
                      _block(width: DezenaBall.size, height: DezenaBall.size),
                  ],
                ),
              ),
            ),
            const SizedBox(height: Spacing.lg),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(Spacing.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _block(width: 144, height: 16),
                    const SizedBox(height: Spacing.lg),
                    _block(width: 224, height: 32),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _block({required double width, required double height}) {
    return Container(
      width: width,
      height: height,
      decoration: ShapeDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        shape: const StadiumBorder(),
      ),
    );
  }
}
