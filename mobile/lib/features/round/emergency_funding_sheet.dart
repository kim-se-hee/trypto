import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../core/constants/exchanges.dart';
import '../../core/format/formatters.dart';
import '../../core/theme/theme.dart';
import '../../core/theme/trypto_colors.dart';
import '../../core/widgets/amount_field.dart';
import '../../core/widgets/exchange_segment.dart';
import '../../core/widgets/parachute.dart';
import 'round_controller.dart';
import 'round_rules.dart';

/// 투입에 성공한 금액과 그 통화.
typedef ChargedFunding = ({int amount, String baseCurrency});

/// 성공하면 투입한 금액을 돌려주고 닫힌다.
Future<ChargedFunding?> showEmergencyFundingSheet(
  BuildContext context, {
  required Exchange initialExchange,
}) {
  return showModalBottomSheet<ChargedFunding>(
    context: context,
    isScrollControlled: true,
    // 아래 메뉴까지 덮는다.
    useRootNavigator: true,
    useSafeArea: true,
    showDragHandle: false,
    // 낙하산이 창 위로 삐져나온다.
    clipBehavior: Clip.none,
    builder: (context) =>
        EmergencyFundingSheet(initialExchange: initialExchange),
  );
}

class EmergencyFundingSheet extends ConsumerStatefulWidget {
  const EmergencyFundingSheet({super.key, required this.initialExchange});

  /// 처음 골라 두는 거래소. 보고 있던 목록의 거래소다.
  final Exchange initialExchange;

  @override
  ConsumerState<EmergencyFundingSheet> createState() =>
      _EmergencyFundingSheetState();
}

class _EmergencyFundingSheetState extends ConsumerState<EmergencyFundingSheet> {
  final TextEditingController _input = TextEditingController();

  /// **UUID v4 필수** — 서버가 `java.util.UUID` 로 역직렬화해 형식이 틀리면 400 이 아니라
  /// 500 을 낸다(사양서 R8-1). 실패해 다시 누를 때 **같은 키를 재사용**한다.
  final String _idempotencyKey = const Uuid().v4();

  late Exchange _exchange = widget.initialExchange;
  int _amount = 0;
  bool _submitting = false;
  String? _submitError;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _setAmount(int amount) {
    setState(() {
      _amount = amount;
      _submitError = null;
    });
    final text = amount == 0 ? '' : formatGrouped(amount);
    if (_input.text == text) return;
    _input.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  Future<void> _submit() async {
    if (_submitting) return;
    setState(() => _submitting = true);

    final error = await ref
        .read(roundControllerProvider.notifier)
        .chargeEmergencyFunding(
          exchangeId: _exchange.id,
          amount: _amount,
          idempotencyKey: _idempotencyKey,
        );
    if (!mounted) return;
    setState(() => _submitting = false);

    if (error != null) {
      setState(() => _submitError = error);
      return;
    }
    Navigator.of(
      context,
    ).pop((amount: _amount, baseCurrency: _exchange.baseCurrency));
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colors = context.tryptoColors;
    final media = MediaQuery.of(context);
    final round = ref.watch(
      roundControllerProvider.select((state) => state.activeRound),
    );
    if (round == null) return const SizedBox.shrink();

    final isUsdt = _exchange.baseCurrency == 'USDT';
    final limit = round.emergencyFundingLimit.toInt();
    final invalid = EmergencyFundingPolicy.validateCharge(
      _amount,
      limit,
      _exchange.baseCurrency,
    );
    final error = _submitError ?? (_amount > 0 ? invalid : null);
    final muted = textTheme.bodyMedium?.copyWith(
      height: 1.55,
      fontWeight: FontWeight.w500,
      color: colors.mutedForeground,
    );

    final form = SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        20,
        26,
        20,
        media.viewInsets.bottom + math.max(18, media.padding.bottom),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('긴급 자금 투입', style: textTheme.headlineSmall),
          const SizedBox(height: 6),
          Text(
            '1회 상한 ${formatGrouped(limit)}원\n'
            '${round.emergencyChargeCount}회 남음',
            style: muted?.copyWith(fontSize: 15),
          ),
          const SizedBox(height: 22),
          Padding(
            padding: const EdgeInsets.only(left: 2, bottom: 8),
            child: Text(
              '투입할 거래소',
              style: textTheme.labelLarge?.copyWith(
                color: colors.mutedForeground,
              ),
            ),
          ),
          ExchangeSegment<int>(
            height: 50,
            fontSize: 15.5,
            items: [
              for (final exchange in ExchangeIds.all)
                SegmentItem(exchange.id, exchange.name),
            ],
            value: _exchange.id,
            onChanged: (id) {
              _exchange = ExchangeIds.byId(id) ?? _exchange;
              _setAmount(0);
            },
          ),
          const SizedBox(height: 12),
          AmountField(
            label: '금액',
            unit: isUsdt ? 'USDT' : '원',
            controller: _input,
            height: 56,
            fontSize: 20,
            allowDecimal: false,
            onChanged: (text) =>
                _setAmount(int.tryParse(text.replaceAll(',', '')) ?? 0),
          ),
          const SizedBox(height: 9),
          // 상한의 25/50/100% 는 원화 금액이라 USDT 칸에 놓으면 원화 금액을 USDT 로 입력하게 된다.
          if (isUsdt)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                '투입 시점의 시세로 환산한 원화가 1회 상한을 넘으면 투입할 수 없습니다.',
                style: muted,
              ),
            )
          else
            _Presets(
              values: EmergencyFundingPolicy.presets(limit),
              selected: _amount,
              onSelected: _setAmount,
            ),
          if (error != null) ...[
            const SizedBox(height: 9),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                error,
                style: textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: colors.negative,
                ),
              ),
            ),
          ],
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                flex: 10,
                child: TextButton(
                  style: TextButton.styleFrom(
                    minimumSize: const Size(0, 54),
                    textStyle: textTheme.titleMedium,
                  ),
                  onPressed: () => Navigator.pop(context),
                  child: const Text('닫기'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 22,
                child: FilledButton(
                  style: TryptoButtons.large(
                    TryptoButtons.highlight(context),
                    height: 54,
                  ),
                  onPressed:
                      invalid == null &&
                          round.emergencyChargeCount > 0 &&
                          !_submitting
                      ? _submit
                      : null,
                  child: const Text('투입하기'),
                ),
              ),
            ],
          ),
        ],
      ),
    );

    return Stack(
      clipBehavior: Clip.none,
      children: [
        form,
        const Positioned(
          top: -62,
          right: 10,
          child: IgnorePointer(child: Parachute(width: 118, height: 153)),
        ),
      ],
    );
  }
}

/// 상한의 25 · 50 · 100% 를 금액으로 적은 버튼.
class _Presets extends StatelessWidget {
  const _Presets({
    required this.values,
    required this.selected,
    required this.onSelected,
  });

  final List<int> values;
  final int selected;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final colors = context.tryptoColors;

    return Row(
      children: [
        for (final (index, value) in values.indexed) ...[
          if (index > 0) const SizedBox(width: 6),
          Expanded(
            child: FilledButton(
              style: TryptoButtons.secondary(context).copyWith(
                minimumSize: const WidgetStatePropertyAll(Size(0, 40)),
                padding: const WidgetStatePropertyAll(EdgeInsets.zero),
                backgroundColor: value == selected
                    ? WidgetStatePropertyAll(colors.accent)
                    : null,
                foregroundColor: value == selected
                    ? WidgetStatePropertyAll(colors.link)
                    : null,
                side: value == selected
                    ? WidgetStatePropertyAll(
                        BorderSide(color: colors.link, width: 2),
                      )
                    : null,
                shape: WidgetStatePropertyAll(
                  RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              onPressed: () => onSelected(value),
              child: Text(
                value % 10000 == 0
                    ? '${formatGrouped(value ~/ 10000)}만'
                    : formatGrouped(value),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
