import 'package:flutter/material.dart';

import '../theme/theme.dart';
import '../theme/trypto_colors.dart';

/// 보여 줄 것이 없는 자리에 놓는 카드. 왜 비었는지와 다음에 할 일을 적는다.
class NoticeCard extends StatelessWidget {
  const NoticeCard({
    super.key,
    required this.title,
    required this.description,
    required this.actionLabel,
    required this.onAction,
  });

  final String title;
  final String description;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 52, 20, 59),
        child: Column(
          children: [
            Text(
              title,
              textAlign: TextAlign.center,
              style: textTheme.titleMedium?.copyWith(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.36,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              description,
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w500,
                color: context.tryptoColors.mutedForeground,
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: 200,
              child: FilledButton(
                style: TryptoButtons.large(null, height: 52),
                onPressed: onAction,
                child: Text(actionLabel),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
