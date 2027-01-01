import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/theme.dart';
import '../theme/trypto_colors.dart';

/// 이름이 왼쪽, 값이 오른쪽에 있는 한 줄 입력칸. 주문과 긴급 자금 투입에 쓴다.
class AmountField extends StatelessWidget {
  const AmountField({
    super.key,
    required this.label,
    required this.controller,
    required this.onChanged,
    this.unit,
    this.trailing,
    this.height = 52,
    this.fontSize = 16,
    this.allowDecimal = true,
  });

  final String label;
  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  /// 값 뒤에 붙는 단위. 버튼을 놓으려면 [trailing] 을 쓴다.
  final String? unit;
  final Widget? trailing;
  final double height;
  final double fontSize;
  final bool allowDecimal;

  @override
  Widget build(BuildContext context) {
    final colors = context.tryptoColors;

    return SizedBox(
      height: height,
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        textAlign: TextAlign.right,
        textAlignVertical: TextAlignVertical.center,
        expands: true,
        maxLines: null,
        keyboardType: TextInputType.numberWithOptions(decimal: allowDecimal),
        inputFormatters: [
          FilteringTextInputFormatter.allow(
            RegExp(allowDecimal ? r'[0-9.,]' : r'[0-9,]'),
          ),
        ],
        style: TryptoText.numeric(
          size: fontSize,
          weight: FontWeight.w700,
          color: colors.foreground,
        ),
        decoration: InputDecoration(
          hintText: '0',
          hintStyle: TryptoText.numeric(
            size: fontSize,
            weight: FontWeight.w700,
            color: colors.subtleForeground,
          ),
          contentPadding: const EdgeInsets.symmetric(horizontal: 8),
          prefixIcon: FieldLabel(label),
          prefixIconConstraints: const BoxConstraints(),
          suffixIcon: trailing ?? FieldUnit(unit ?? ''),
          suffixIconConstraints: const BoxConstraints(),
        ),
      ),
    );
  }
}

/// 고칠 수 없는 값을 입력칸과 같은 모양으로 보여 준다.
class FixedField extends StatelessWidget {
  const FixedField({
    super.key,
    required this.label,
    required this.value,
    required this.unit,
    this.height = 52,
  });

  final String label;
  final String value;
  final String unit;
  final double height;

  @override
  Widget build(BuildContext context) {
    final colors = context.tryptoColors;

    return Container(
      height: height,
      decoration: BoxDecoration(
        color: colors.muted,
        border: Border.all(color: colors.input),
        borderRadius: BorderRadius.circular(TryptoRadius.lg),
      ),
      child: Row(
        children: [
          FieldLabel(label),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Text(
                value,
                maxLines: 1,
                textAlign: TextAlign.right,
                overflow: TextOverflow.ellipsis,
                style: TryptoText.numeric(
                  size: 16,
                  weight: FontWeight.w700,
                  color: colors.mutedForeground,
                ),
              ),
            ),
          ),
          FieldUnit(unit),
        ],
      ),
    );
  }
}

class FieldLabel extends StatelessWidget {
  const FieldLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 16),
    child: Text(
      text,
      style: Theme.of(context).textTheme.bodySmall?.copyWith(
        color: context.tryptoColors.mutedForeground,
      ),
    ),
  );
}

class FieldUnit extends StatelessWidget {
  const FieldUnit(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(right: 16),
    child: Text(
      text,
      style: Theme.of(context).textTheme.bodySmall?.copyWith(
        color: context.tryptoColors.subtleForeground,
      ),
    ),
  );
}
