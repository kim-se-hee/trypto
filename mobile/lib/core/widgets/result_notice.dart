import 'package:flutter/material.dart';

import '../theme/theme.dart';
import '../theme/trypto_colors.dart';

/// 주문이나 출금을 마친 뒤 창 안에 띄우는 안내.
class ResultNotice extends StatelessWidget {
  const ResultNotice({super.key, required this.title, required this.detail});

  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colors = context.tryptoColors;

    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: colors.primarySoft,
          borderRadius: BorderRadius.circular(TryptoRadius.lg),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w700,
                color: colors.onPrimarySoft,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              detail,
              style: textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w500,
                color: colors.onPrimarySoft,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
