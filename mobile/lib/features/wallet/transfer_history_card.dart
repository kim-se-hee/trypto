import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/api/api_exception.dart';
import '../../core/format/formatters.dart';
import '../../core/format/hangul.dart';
import '../../core/format/server_time.dart';
import '../../core/theme/theme.dart';
import '../../core/theme/trypto_colors.dart';
import '../../core/widgets/exchange_segment.dart';
import '../../models/cursor_page.dart';
import '../../models/enums.dart';
import '../../models/transfer.dart';
import 'transfer_history.dart';

/// 12월 21일 09:40
final DateFormat _time = DateFormat('M월 d일 HH:mm', 'en_US');

class TransferHistoryCard extends StatelessWidget {
  const TransferHistoryCard({
    super.key,
    required this.history,
    required this.filter,
    required this.walletNames,
    required this.onFilter,
    required this.onRetry,
    required this.onLoadMore,
  });

  final AsyncValue<TransferHistory> history;
  final TransferType filter;

  /// 지갑 번호로 거래소 이름을 찾는다.
  final Map<int, String> walletNames;
  final ValueChanged<TransferType> onFilter;
  final VoidCallback onRetry;
  final VoidCallback onLoadMore;

  String get _emptyMessage => switch (filter) {
    TransferType.deposit => '입금한 내역이 없습니다.',
    TransferType.withdraw => '출금한 내역이 없습니다.',
    _ => '이체 내역이 없습니다.',
  };

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(19, 13, 15, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '이체 내역',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                ExchangeSegment<TransferType>(
                  fullWidth: false,
                  height: 54,
                  items: const [
                    SegmentItem(TransferType.all, '전체'),
                    SegmentItem(TransferType.deposit, '입금'),
                    SegmentItem(TransferType.withdraw, '출금'),
                  ],
                  value: filter,
                  onChanged: onFilter,
                ),
              ],
            ),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: history.when(
                // 실패한 뒤 다시 시도하면 불러오는 중이라고 알린다.
                skipLoadingOnRefresh: !history.hasError,
                loading: () => const _Message('이체 내역을 불러오는 중입니다.'),
                error: (error, _) => _Message(
                  error.asApiException.userMessage,
                  onRetry: onRetry,
                ),
                data: (history) => history.items.isEmpty
                    ? _Message(_emptyMessage)
                    : _items(history),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _items(TransferHistory history) => Column(
    children: [
      for (final item in history.items) ...[
        const Divider(height: 1),
        _TransferRow(
          item: item,
          counterpart: walletNames[item.counterpartWalletId],
        ),
      ],
      if (history.nextCursor != null)
        history.more == LoadMoreStatus.failed
            ? _Message('내역을 더 불러오지 못했습니다.', onRetry: onLoadMore)
            : const _Message('불러오는 중입니다.'),
    ],
  );
}

class _Message extends StatelessWidget {
  const _Message(this.text, {this.onRetry});

  final String text;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const Divider(height: 1),
        const SizedBox(height: 28),
        Text(
          text,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w500,
            color: context.tryptoColors.mutedForeground,
          ),
        ),
        if (onRetry != null)
          TextButton(
            style: TryptoButtons.link(
              context,
            ).copyWith(minimumSize: const WidgetStatePropertyAll(Size(0, 44))),
            onPressed: onRetry,
            child: const Text('다시 시도'),
          ),
        const SizedBox(height: 24),
      ],
    );
  }
}

class _TransferRow extends StatelessWidget {
  const _TransferRow({required this.item, required this.counterpart});

  final TransferHistoryItem item;
  final String? counterpart;

  @override
  Widget build(BuildContext context) {
    final colors = context.tryptoColors;
    final textTheme = Theme.of(context).textTheme;
    final isDeposit = item.type == TransferType.deposit;
    final title = switch (counterpart) {
      null => isDeposit ? '입금' : '출금',
      final name => isDeposit ? '$name에서 입금' : '${withDirection(name)} 출금',
    };

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 11),
      child: Row(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: textTheme.labelLarge?.copyWith(
                  fontSize: 14.5,
                  height: 1.3,
                ),
              ),
              Text(
                _time.format(ServerTime.kstWallClock(item.createdAt)),
                style: textTheme.bodySmall?.copyWith(
                  fontSize: 12.5,
                  height: 1.3,
                  fontWeight: FontWeight.w500,
                  color: colors.subtleForeground,
                ),
              ),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              '${withSign(isDeposit ? 1 : -1, formatQuantityTrimmed(item.amount))} '
              '${item.coinSymbol}',
              textAlign: TextAlign.right,
              style: textTheme.labelLarge?.copyWith(
                fontSize: 14.5,
                fontWeight: FontWeight.w700,
                color: isDeposit ? colors.positive : colors.foreground,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
