import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/trypto_colors.dart';

/// 누르면 그 칸으로 정렬하는 표 제목.
class SortLabel extends StatelessWidget {
  const SortLabel({
    super.key,
    required this.label,
    required this.isActive,
    required this.descending,
    required this.onTap,
    this.alignment = Alignment.centerRight,
    this.fontSize,
  });

  final String label;
  final bool isActive;
  final bool descending;
  final VoidCallback onTap;
  final Alignment alignment;
  final double? fontSize;

  @override
  Widget build(BuildContext context) {
    final colors = context.tryptoColors;

    return Semantics(
      button: true,
      selected: isActive,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Align(
          alignment: alignment,
          widthFactor: 1,
          // 화살표는 글자 밖에 띄워 제목과 아래 숫자의 끝을 맞춘다.
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Text(
                label,
                maxLines: 1,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  fontSize: fontSize,
                  fontWeight: FontWeight.w600,
                  color: isActive ? colors.foreground : colors.subtleForeground,
                ),
              ),
              if (isActive)
                Positioned(
                  right: -11,
                  top: 0,
                  bottom: 0,
                  child: Icon(
                    descending ? LucideIcons.arrowDown : LucideIcons.arrowUp,
                    size: 10,
                    color: colors.link,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
