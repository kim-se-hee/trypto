import 'package:flutter/material.dart';

import '../theme/trypto_colors.dart';

/// 낙하산을 탄 코인. 어두운 바탕에서는 줄이 묻히지 않게 밝은 그림을 쓴다.
class Parachute extends StatelessWidget {
  const Parachute({super.key, required this.width, required this.height});

  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final isDark = context.tryptoColors.brightness == Brightness.dark;

    return Image.asset(
      'assets/images/parachute-${isDark ? 'dark' : 'light'}.webp',
      width: width,
      height: height,
      filterQuality: FilterQuality.medium,
      excludeFromSemantics: true,
    );
  }
}
