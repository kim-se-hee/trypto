import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/theme/theme.dart';
import '../../core/theme/trypto_colors.dart';

/// 초성 질의(`ㅂㅌ`)와 자모 질의(`비트`)를 모두 받는다. 조합 중인 글자도 `onChanged` 로
/// 그대로 흘러오며, 자모 분해가 자판 입력 순서를 따르므로 그 상태에서도 맞아떨어진다.
class CoinSearchField extends StatelessWidget {
  const CoinSearchField({
    super.key,
    required this.controller,
    required this.onChanged,
    this.hintText = '이름, 심볼, 초성',
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final String hintText;

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder border(Color color, {double width = 1}) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(TryptoRadius.md),
          borderSide: BorderSide(color: color, width: width),
        );

    const fontSize = 15.0;
    final textStyle = Theme.of(context).textTheme.bodyMedium;

    return TextField(
      controller: controller,
      onChanged: onChanged,
      style: textStyle?.copyWith(fontSize: fontSize),
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: hintText,
        hintMaxLines: 1,
        hintStyle: textStyle?.copyWith(
          fontSize: fontSize,
          color: context.tryptoColors.subtleForeground,
        ),
        enabledBorder: border(context.tryptoColors.input),
        focusedBorder: border(context.tryptoColors.link, width: 2),
        prefixIcon: const Padding(
          padding: EdgeInsets.only(left: 14, right: 5),
          child: Icon(LucideIcons.search, size: 16),
        ),
        prefixIconConstraints: const BoxConstraints(),
        suffixIcon: ValueListenableBuilder(
          valueListenable: controller,
          builder: (context, value, _) => value.text.isEmpty
              ? const SizedBox.shrink()
              : IconButton(
                  icon: const Icon(LucideIcons.x, size: 16),
                  tooltip: '지우기',
                  onPressed: () {
                    controller.clear();
                    onChanged('');
                  },
                ),
        ),
        suffixIconConstraints: const BoxConstraints(),
        contentPadding: const EdgeInsets.symmetric(vertical: 12),
      ),
    );
  }
}
