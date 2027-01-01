import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

import '../../core/format/formatters.dart';
import '../../core/theme/theme.dart';
import '../../core/theme/trypto_colors.dart';
import '../../core/widgets/coin_icon.dart';
import '../../core/widgets/coin_tone.dart';
import 'donut.dart';

/// 조각의 앞면과 아래쪽 두께. 웹 `index.css` 의 `--slice-*` 와 같은 값이다.
typedef _SliceColors = ({Color face, Color edge});

class _SlicePalette {
  const _SlicePalette({
    required this.cash,
    required this.rest,
    required this.coins,
  });

  final _SliceColors cash;
  final _SliceColors rest;
  final Map<CoinTone, _SliceColors> coins;

  static const light = _SlicePalette(
    cash: (face: Color(0xFFCDBFEE), edge: Color(0xFFA995DB)),
    rest: (face: Color(0xFF665694), edge: Color(0xFF483A70)),
    coins: {
      CoinTone.yellow: (face: Color(0xFFE7AA02), edge: Color(0xFFB57F00)),
      CoinTone.teal: (face: Color(0xFF24C0C8), edge: Color(0xFF128A91)),
      CoinTone.violet: (face: Color(0xFF7A4BE0), edge: Color(0xFF5930B4)),
      CoinTone.pink: (face: Color(0xFFF584B6), edge: Color(0xFFCF5E92)),
      CoinTone.blue: (face: Color(0xFF4583EC), edge: Color(0xFF2C5EB8)),
    },
  );

  static const dark = _SlicePalette(
    cash: (face: Color(0xFF6A5AA6), edge: Color(0xFF443774)),
    rest: (face: Color(0xFFA99CD0), edge: Color(0xFF7A6CA3)),
    coins: {
      CoinTone.yellow: (face: Color(0xFFC99200), edge: Color(0xFF8A6300)),
      CoinTone.teal: (face: Color(0xFF16A3A9), edge: Color(0xFF0C6C71)),
      CoinTone.violet: (face: Color(0xFF8B62EC), edge: Color(0xFF5F3DB5)),
      CoinTone.pink: (face: Color(0xFFDD649F), edge: Color(0xFF99396A)),
      CoinTone.blue: (face: Color(0xFF3F86E8), edge: Color(0xFF285AA3)),
    },
  );

  static _SlicePalette of(BuildContext context) =>
      context.tryptoColors.brightness == Brightness.dark ? dark : light;

  _SliceColors operator [](DonutSlice slice) =>
      slice.kind == SliceKind.cash ? cash : coins[slice.tone] ?? rest;
}

const Duration _motion = Duration(milliseconds: 180);
const double _faded = 0.32;

String _percent(DonutSlice slice) =>
    '${(slice.ratio * 100).toStringAsFixed(1)}%';

/// 총 보유자산이 무엇으로 이루어졌는지 보여 주는 도넛 차트. 조각이나 범례를 누르면 가운데에
/// 그 금액이 나오고, 한 번 더 누르면 돌아온다.
class DonutChart extends StatefulWidget {
  const DonutChart({
    super.key,
    required this.slices,
    required this.baseCurrency,
  });

  final List<DonutSlice> slices;
  final String baseCurrency;

  @override
  State<DonutChart> createState() => _DonutChartState();
}

class _DonutChartState extends State<DonutChart>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: _motion,
    value: 1,
  );

  /// 고른 조각의 이름. 시세가 움직여 순서가 바뀌어도 고른 것이 유지되게 이름으로 기억한다.
  String? _selected;
  String? _previous;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _toggle(String? label) {
    final next = label == _selected ? null : label;
    if (next == _selected) return;
    setState(() {
      _previous = _selected;
      _selected = next;
    });
    _controller.forward(from: MediaQuery.disableAnimationsOf(context) ? 1 : 0);
  }

  @override
  Widget build(BuildContext context) {
    final slices = widget.slices;
    final selected = slices
        .where((slice) => slice.label == _selected)
        .firstOrNull;

    var start = 0.0;
    final paths = <Path>[];
    for (final slice in slices) {
      paths.add(donutSlicePath(start, slice.ratio));
      start += slice.ratio;
    }

    return Column(
      children: [
        Semantics(
          label:
              '자산 구성 도넛 차트: '
              '${slices.map((s) => '${s.label} ${_percent(s)}').join(', ')}',
          excludeSemantics: true,
          child: GestureDetector(
            onTapUp: (details) {
              final index = paths.indexWhere(
                (path) => path.contains(details.localPosition),
              );
              _toggle(index < 0 ? null : slices[index].label);
            },
            child: CustomPaint(
              size: kDonutSize,
              painter: _DonutPainter(
                slices: slices,
                paths: paths,
                palette: _SlicePalette.of(context),
                from: _previous,
                to: selected?.label,
                progress: _controller,
              ),
              child: SizedBox.fromSize(
                size: kDonutSize,
                child: Align(
                  alignment: const Alignment(0, -0.01),
                  child: _Center(
                    selected: selected,
                    total: slices.fold(0, (sum, slice) => sum + slice.value),
                    baseCurrency: widget.baseCurrency,
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        for (var i = 0; i < slices.length; i += 2)
          Row(
            children: [
              for (var j = i; j < i + 2; j++) ...[
                if (j > i) const SizedBox(width: 4),
                Expanded(
                  child: j < slices.length
                      ? _LegendItem(
                          slice: slices[j],
                          isSelected: slices[j] == selected,
                          isFaded: selected != null && slices[j] != selected,
                          onTap: () => _toggle(slices[j].label),
                        )
                      : const SizedBox(),
                ),
              ],
            ],
          ),
      ],
    );
  }
}

class _Center extends StatelessWidget {
  const _Center({
    required this.selected,
    required this.total,
    required this.baseCurrency,
  });

  final DonutSlice? selected;
  final double total;
  final String baseCurrency;

  @override
  Widget build(BuildContext context) {
    final slice = selected;
    final textTheme = Theme.of(context).textTheme;
    final caption = textTheme.labelLarge?.copyWith(
      fontSize: slice == null ? 13.5 : 14,
      fontWeight: slice == null ? FontWeight.w600 : FontWeight.w700,
      color: context.tryptoColors.mutedForeground,
    );
    TextStyle? display(double size) => textTheme.titleLarge?.copyWith(
      fontSize: size,
      height: 1.2,
      letterSpacing: size * -0.02,
    );

    // 금액이 길거나 글자를 키워 쓰면 고리에 닿지 않게 줄인다.
    return SizedBox(
      width: 142,
      height: 110,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (slice == null) ...[
              Text('총 자산', style: caption),
              Text(formatCurrency(total, baseCurrency), style: display(19.5)),
            ] else ...[
              Text(slice.name, style: caption),
              Text(_percent(slice), style: display(27)),
              Text(
                formatCurrency(slice.value, baseCurrency),
                style: textTheme.labelLarge?.copyWith(fontSize: 13.5),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({
    required this.slice,
    required this.isSelected,
    required this.isFaded,
    required this.onTap,
  });

  final DonutSlice slice;
  final bool isSelected;
  final bool isFaded;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(
      context,
    ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700);

    return Semantics(
      button: true,
      selected: isSelected,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedOpacity(
          duration: _motion,
          opacity: isFaded ? _faded : 1,
          child: AnimatedContainer(
            duration: _motion,
            height: 40,
            padding: const EdgeInsets.symmetric(horizontal: 7),
            decoration: BoxDecoration(
              color: isSelected
                  ? context.tryptoColors.muted
                  : context.tryptoColors.muted.withValues(alpha: 0),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                _SliceIcon(slice: slice),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    slice.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: style,
                  ),
                ),
                Text(_percent(slice), maxLines: 1, style: style),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 범례에서 조각을 가리키는 동그란 표시. 조각과 같은 색이어야 짝을 찾을 수 있다.
class _SliceIcon extends StatelessWidget {
  const _SliceIcon({required this.slice});

  final DonutSlice slice;

  static const double _size = 26;

  @override
  Widget build(BuildContext context) {
    if (slice.tone != null) {
      return CoinIcon(symbol: slice.label, size: _size, tone: slice.tone);
    }

    final colors = context.tryptoColors;
    final slices = _SlicePalette.of(context)[slice];
    final isCash = slice.kind == SliceKind.cash;
    return Container(
      width: _size,
      height: _size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: slices.face,
        shape: BoxShape.circle,
        border: Border.all(color: slices.edge, width: 2),
      ),
      child: Text(
        isCash
            ? (slice.label == 'KRW' ? '₩' : r'$')
            : slice.label.substring(0, 1),
        textScaler: TextScaler.noScaling,
        style: TextStyle(
          fontFamily: TryptoFonts.display,
          fontSize: 11,
          height: 1,
          fontWeight: FontWeight.w800,
          color: isCash ? colors.foreground : colors.card,
        ),
      ),
    );
  }
}

/// 같은 모양을 조금 내려 먼저 깔아 두께를 만든다. 고른 조각은 떠오르고 나머지는 흐려진다.
class _DonutPainter extends CustomPainter {
  _DonutPainter({
    required this.slices,
    required this.paths,
    required this.palette,
    required this.from,
    required this.to,
    required this.progress,
  }) : super(repaint: progress);

  final List<DonutSlice> slices;
  final List<Path> paths;
  final _SlicePalette palette;

  /// 방금 전에 골랐던 조각과 지금 고른 조각.
  final String? from;
  final String? to;
  final Animation<double> progress;

  @override
  void paint(Canvas canvas, Size size) {
    final t = Curves.ease.transform(progress.value);

    /// 고른 상태에 따라 달라지는 값을 이전 상태에서 지금 상태로 잇는다.
    double blend(DonutSlice slice, double Function(String? selected) valueOf) =>
        lerpDouble(valueOf(from), valueOf(to), t)!;
    bool fades(DonutSlice slice, String? selected) =>
        selected != null && selected != slice.label;

    for (final (i, slice) in slices.indexed) {
      final alpha = blend(slice, (selected) => fades(slice, selected) ? 0 : 1);
      canvas.drawPath(
        paths[i].shift(const Offset(0, 7)),
        Paint()..color = palette[slice].edge.withValues(alpha: alpha),
      );
    }
    for (final (i, slice) in slices.indexed) {
      final alpha = blend(
        slice,
        (selected) => fades(slice, selected) ? _faded : 1,
      );
      final lift = blend(slice, (selected) => selected == slice.label ? -3 : 0);
      canvas.drawPath(
        paths[i].shift(Offset(0, lift)),
        Paint()..color = palette[slice].face.withValues(alpha: alpha),
      );
    }
  }

  @override
  bool shouldRepaint(_DonutPainter old) =>
      old.slices != slices ||
      old.palette != palette ||
      old.from != from ||
      old.to != to;
}
