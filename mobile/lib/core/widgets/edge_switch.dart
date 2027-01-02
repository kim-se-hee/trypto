import 'package:flutter/material.dart';

import '../theme/edge_border.dart';
import '../theme/theme.dart';
import '../theme/trypto_colors.dart';

/// 아래쪽에 두께가 있는 스위치. 누르는 일은 감싸는 줄이 맡는다.
class EdgeSwitch extends StatelessWidget {
  const EdgeSwitch({super.key, required this.value, this.isMuted = false});

  final bool value;

  /// 나란히 놓인 다른 스위치와 성격이 다를 때. 켠 색을 가라앉힌다.
  final bool isMuted;

  @override
  Widget build(BuildContext context) {
    final colors = context.tryptoColors;
    final (background, edge) = switch ((value, isMuted)) {
      (false, _) => (colors.switchOff, colors.switchOffEdge),
      (true, false) => (colors.primary, colors.primaryEdge),
      (true, true) => (colors.switchMuted, colors.switchMutedEdge),
    };

    return Container(
      width: 46,
      height: 28,
      padding: const EdgeInsets.fromLTRB(4, 2.5, 4, 5.5),
      decoration: ShapeDecoration(
        color: background,
        shape: EdgeBorder(radius: 14, edgeColor: edge, edgeWidth: 3),
      ),
      child: AnimatedAlign(
        duration: TryptoMotion.colorTransition,
        alignment: value ? Alignment.centerRight : Alignment.centerLeft,
        child: const SizedBox.square(
          dimension: 20,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
          ),
        ),
      ),
    );
  }
}
