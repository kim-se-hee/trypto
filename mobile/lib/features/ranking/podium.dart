import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/format/formatters.dart';
import '../../core/theme/trypto_colors.dart';
import '../../models/ranking.dart';

/// 1위부터 3위까지 올라선 시상대. 1위를 가운데에 가장 높게 세우고 2위는 왼쪽, 3위는 오른쪽에 둔다.
class Podium extends StatelessWidget {
  const Podium({super.key, required this.entries, required this.onTap});

  /// 참여자가 적으면 셋보다 적다.
  final List<RankingItem> entries;
  final ValueChanged<RankingItem> onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.tryptoColors;
    final mode = colors.brightness == Brightness.dark ? 'dark' : 'light';

    Widget step(int index, _Step step) => Expanded(
      child: index < entries.length
          ? _PodiumStep(
              item: entries[index],
              step: step,
              onTap: () => onTap(entries[index]),
            )
          : const SizedBox.shrink(),
    );

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(
        top: Radius.circular(30),
        bottom: Radius.circular(24),
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [colors.primarySoft, colors.accent],
          ),
        ),
        child: Stack(
          children: [
            Positioned(
              left: -46,
              top: 26,
              child: _Picture('cloud-left-$mode', width: 210),
            ),
            Positioned(
              right: -34,
              top: 62,
              child: _Picture('cloud-right-$mode', width: 220),
            ),
            Positioned(
              left: 0,
              top: 0,
              right: 0,
              // 아래쪽 테두리는 그리지 않는다.
              bottom: -2,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  border: Border.all(color: colors.outlineBorder),
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(30),
                    bottom: Radius.circular(24),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 26, 16, 0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  step(
                    1,
                    _Step(
                      trophy: 'trophy-silver',
                      trophyWidth: 122,
                      height: 154,
                      color: colors.primary,
                      foreground: colors.onPrimary,
                    ),
                  ),
                  const SizedBox(width: 10),
                  step(
                    0,
                    _Step(
                      trophy: 'trophy-gold',
                      trophyWidth: 158,
                      height: 184,
                      color: colors.highlight,
                      foreground: colors.onHighlight,
                    ),
                  ),
                  const SizedBox(width: 10),
                  step(
                    2,
                    _Step(
                      trophy: 'trophy-bronze',
                      trophyWidth: 122,
                      height: 136,
                      color: colors.brand,
                      foreground: colors.onBrand,
                    ),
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

class _Step {
  const _Step({
    required this.trophy,
    required this.trophyWidth,
    required this.height,
    required this.color,
    required this.foreground,
  });

  final String trophy;

  /// 칸이 넉넉할 때의 너비.
  final double trophyWidth;
  final double height;
  final Color color;
  final Color foreground;
}

class _PodiumStep extends StatelessWidget {
  const _PodiumStep({
    required this.item,
    required this.step,
    required this.onTap,
  });

  final RankingItem item;
  final _Step step;
  final VoidCallback onTap;

  static const _radius = BorderRadius.vertical(top: Radius.circular(22));

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final display = textTheme.titleLarge?.copyWith(color: step.foreground);
    final label = textTheme.labelLarge?.copyWith(
      color: step.foreground,
      height: 1.2,
    );

    return Column(
      // 트로피가 단 위에 겹쳐 서도록 단을 먼저 그린다.
      verticalDirection: VerticalDirection.up,
      mainAxisSize: MainAxisSize.min,
      children: [
        CustomPaint(
          painter: _StepPainter(step.color),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: _radius,
              onTap: onTap,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minWidth: double.infinity,
                  minHeight: step.height,
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(6, 20, 6, 12),
                  child: Column(
                    children: [
                      Text(
                        '${item.rank}',
                        style: display?.copyWith(fontSize: 26, height: 1.1),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        item.nickname,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: label?.copyWith(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 1),
                      // 좁은 칸에서 수익률이 길면 잘리지 않게 글자를 줄인다.
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          formatProfitPercent(item.profitRate),
                          style: display?.copyWith(fontSize: 23, height: 1.3),
                        ),
                      ),
                      const SizedBox(height: 1),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '${formatGrouped(item.tradeCount)}회 거래',
                          style: label?.copyWith(fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        LayoutBuilder(
          builder: (context, constraints) => Transform.translate(
            offset: const Offset(0, 2),
            child: _Picture(
              step.trophy,
              width: math.min(constraints.maxWidth * 0.78, step.trophyWidth),
            ),
          ),
        ),
      ],
    );
  }
}

/// 위쪽 모서리가 둥글고 윗면이 밝은 단.
class _StepPainter extends CustomPainter {
  const _StepPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final box = _PodiumStep._radius.toRRect(Offset.zero & size);
    canvas
      ..drawRRect(box, Paint()..color = color)
      ..drawPath(
        Path.combine(
          PathOperation.difference,
          Path()..addRRect(box),
          Path()..addRRect(box.shift(const Offset(0, 9))),
        ),
        Paint()..color = Colors.white.withValues(alpha: 0.28),
      );
  }

  @override
  bool shouldRepaint(_StepPainter oldDelegate) => oldDelegate.color != color;
}

class _Picture extends StatelessWidget {
  const _Picture(this.name, {required this.width});

  final String name;
  final double width;

  @override
  Widget build(BuildContext context) => Image.asset(
    'assets/images/$name.webp',
    width: width,
    filterQuality: FilterQuality.medium,
    excludeFromSemantics: true,
  );
}
