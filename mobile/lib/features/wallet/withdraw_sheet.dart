import 'dart:math' as math;

import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../core/api/api_exception.dart';
import '../../core/format/formatters.dart';
import '../../core/format/hangul.dart';
import '../../core/theme/theme.dart';
import '../../core/theme/trypto_colors.dart';
import '../../core/widgets/amount_field.dart';
import '../../core/widgets/result_notice.dart';
import '../../models/enums.dart';
import '../../models/round.dart';
import '../../models/transfer.dart';
import 'transfer_repository.dart';
import 'wallet_assets.dart';
import 'withdrawal.dart';

/// 코인을 누르면 아래에서 올라오는 출금 창.
Future<void> showWithdrawSheet(
  BuildContext context, {
  required ActiveRound round,
  required WalletKey from,
  required WalletAsset asset,
  required void Function(TransferHistoryItem transfer, Decimal amount)
  onWithdrawn,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  useRootNavigator: true,
  showDragHandle: false,
  builder: (context) => WithdrawSheet(
    round: round,
    from: from,
    asset: asset,
    onWithdrawn: onWithdrawn,
  ),
);

class WithdrawSheet extends ConsumerStatefulWidget {
  const WithdrawSheet({
    super.key,
    required this.round,
    required this.from,
    required this.asset,
    required this.onWithdrawn,
  });

  final ActiveRound round;
  final WalletKey from;

  /// 창을 열 때의 코인. 그 뒤의 잔고는 [walletSnapshotProvider] 에서 읽는다.
  final WalletAsset asset;
  final void Function(TransferHistoryItem transfer, Decimal amount) onWithdrawn;

  @override
  ConsumerState<WithdrawSheet> createState() => _WithdrawSheetState();
}

class _WithdrawSheetState extends ConsumerState<WithdrawSheet> {
  final TextEditingController _amountInput = TextEditingController();

  int? _chosenWalletId;
  bool _submitting = false;
  String? _error;

  /// 방금 마친 출금. "바이낸스로 3 SOL"
  String? _done;

  /// 응답을 못 받고 다시 누르면 앞선 출금이 이미 처리됐을 수 있다. 내용이 같으면 같은 키로 보내
  /// 두 번 나가지 않게 한다.
  ({int toWalletId, Decimal amount, String idempotencyKey})? _attempt;

  @override
  void dispose() {
    _amountInput.dispose();
    super.dispose();
  }

  void _fillMax(double available) {
    final text = formatQuantityTrimmed(available);
    _amountInput.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    setState(() => _error = null);
  }

  Future<void> _submit(WithdrawDestination to, double available) async {
    if (_submitting) return;

    final amount = parseWithdrawAmount(_amountInput.text);
    final invalid = validateWithdrawAmount(amount, available);
    setState(() {
      _error = invalid;
      _done = null;
      _submitting = invalid == null;
    });
    if (invalid != null) return;

    final previous = _attempt;
    final attempt =
        previous?.toWalletId == to.walletId && previous?.amount == amount
        ? previous!
        : (
            toWalletId: to.walletId,
            amount: amount,
            idempotencyKey: const Uuid().v4(),
          );
    _attempt = attempt;

    final asset = widget.asset;
    try {
      final result = await ref
          .read(transferRepositoryProvider)
          .transfer(
            TransferCoinRequest(
              idempotencyKey: attempt.idempotencyKey,
              fromWalletId: widget.from.walletId,
              toWalletId: to.walletId,
              coinId: asset.coinId,
              amount: amount.toDouble(),
            ),
          );
      // 기다리는 사이 창을 닫았어도 출금은 끝났으므로 화면에는 알린다.
      final now = DateTime.now();
      widget.onWithdrawn(
        TransferHistoryItem(
          transferId: result.transferId,
          type: TransferType.withdraw,
          counterpartWalletId: to.walletId,
          coinId: asset.coinId,
          coinSymbol: asset.symbol,
          amount: amount.toDouble(),
          status: result.status,
          createdAt: now,
          completedAt: now,
        ),
        amount,
      );
      if (!mounted) return;
      _amountInput.clear();
      setState(() {
        _attempt = null;
        _done =
            '${withDirection(to.name)} '
            '${formatQuantityTrimmed(amount.toDouble())} ${asset.symbol}';
      });
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.userMessage);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.tryptoColors;
    final textTheme = Theme.of(context).textTheme;
    final media = MediaQuery.of(context);

    final symbol = widget.asset.symbol;
    final available =
        ref
            .watch(walletSnapshotProvider(widget.from))
            .valueOrNull
            ?.assetOf(widget.asset.coinId)
            ?.available ??
        widget.asset.available;
    final destinations = withdrawDestinations(
      round: widget.round,
      fromWalletId: widget.from.walletId,
      coinId: widget.asset.coinId,
      listedCoinIds: ref.watch(listedCoinIdsProvider),
    );
    final sendable = destinations.where((it) => it.isListed);
    final destination =
        sendable.where((it) => it.walletId == _chosenWalletId).firstOrNull ??
        sendable.firstOrNull;
    final unlisted = [
      for (final it in destinations)
        if (!it.isListed) it.name,
    ];

    final guide = textTheme.bodySmall?.copyWith(
      fontSize: 13,
      fontWeight: FontWeight.w500,
      color: colors.mutedForeground,
    );

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        20,
        24,
        20,
        media.viewInsets.bottom + math.max(24, media.padding.bottom),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '$symbol 출금',
            style: textTheme.titleLarge?.copyWith(
              fontSize: 23,
              height: 1.35,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.46,
            ),
          ),
          const SizedBox(height: 18),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Text(
              '보낼 곳',
              style: textTheme.labelLarge?.copyWith(
                fontSize: 13.5,
                color: colors.mutedForeground,
              ),
            ),
          ),
          const SizedBox(height: 8),
          if (destinations.isEmpty)
            Text('보낼 수 있는 다른 거래소가 없습니다.', style: guide)
          else
            Row(
              spacing: 7,
              children: [
                for (final it in destinations)
                  Expanded(
                    child: _DestinationButton(
                      name: it.name,
                      isChosen: it.walletId == destination?.walletId,
                      onTap: it.isListed
                          ? () => setState(() => _chosenWalletId = it.walletId)
                          : null,
                    ),
                  ),
              ],
            ),
          if (unlisted.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text('${unlisted.join(', ')}에는 상장되지 않은 코인입니다.', style: guide),
          ],
          const SizedBox(height: 12),
          AmountField(
            label: '수량',
            fontSize: 18,
            controller: _amountInput,
            onChanged: (_) => setState(() => _error = null),
            trailing: Padding(
              padding: const EdgeInsets.only(right: 7),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    symbol,
                    style: textTheme.bodySmall?.copyWith(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: colors.subtleForeground,
                    ),
                  ),
                  const SizedBox(width: 10),
                  _MaxButton(
                    onPressed: available > 0 ? () => _fillMax(available) : null,
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(3, 9, 3, 14),
            child: Row(
              children: [
                Text('출금 가능', style: guide),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${formatQuantityTrimmed(available)} $symbol',
                    textAlign: TextAlign.right,
                    style: guide?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: colors.foreground,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (_error case final error?)
            Padding(
              padding: const EdgeInsets.fromLTRB(2, 0, 2, 12),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  error,
                  style: textTheme.bodySmall?.copyWith(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: colors.negative,
                  ),
                ),
              ),
            ),
          if (_done case final detail?)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: ResultNotice(title: '출금이 완료되었습니다.', detail: detail),
            ),
          FilledButton(
            style: TryptoButtons.large(null, height: 52),
            onPressed: destination == null || available <= 0 || _submitting
                ? null
                : () => _submit(destination, available),
            child: const Text('출금하기'),
          ),
        ],
      ),
    );
  }
}

class _DestinationButton extends StatelessWidget {
  const _DestinationButton({
    required this.name,
    required this.isChosen,
    required this.onTap,
  });

  final String name;
  final bool isChosen;

  /// null 이면 고를 수 없다.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.tryptoColors;

    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: isChosen,
      child: Opacity(
        opacity: onTap == null ? .42 : 1,
        child: Material(
          color: isChosen ? colors.accent : Colors.transparent,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(
              color: isChosen ? colors.link : colors.input,
              width: isChosen ? 2 : 1,
            ),
          ),
          child: InkWell(
            onTap: onTap,
            child: Container(
              height: 46,
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  fontSize: 14.5,
                  fontWeight: isChosen ? FontWeight.w700 : FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MaxButton extends StatelessWidget {
  const _MaxButton({required this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = context.tryptoColors;

    return TextButton(
      style: TextButton.styleFrom(
        minimumSize: const Size(0, 36),
        padding: const EdgeInsets.symmetric(horizontal: 13),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        backgroundColor: colors.primarySoft,
        foregroundColor: colors.onPrimarySoft,
        disabledBackgroundColor: colors.primarySoft.withValues(alpha: .42),
        disabledForegroundColor: colors.onPrimarySoft.withValues(alpha: .42),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
        textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
          fontSize: 13,
          fontWeight: FontWeight.w700,
        ),
      ),
      onPressed: onPressed,
      child: const Text('최대'),
    );
  }
}
