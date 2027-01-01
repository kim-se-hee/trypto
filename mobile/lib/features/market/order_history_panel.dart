import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/format/formatters.dart';
import '../../core/theme/theme.dart';
import '../../core/theme/trypto_colors.dart';
import '../../core/widgets/exchange_segment.dart';
import '../../models/enums.dart';
import '../../models/order.dart';
import 'order_list.dart';

/// 수량은 웹과 같이 8자리로 적는다.
final NumberFormat _quantity = NumberFormat('#,##0.00000000', 'en_US');
final DateFormat _time = DateFormat('MM-dd HH:mm', 'en_US');

const double _kRowHeight = 58;
const double _kHeaderHeight = 76;
const double _kEmptyHeight = 72;

/// 코인 상세에서 차트 아래에 놓이는 내 주문.
class OrderHistoryPanel extends StatelessWidget {
  const OrderHistoryPanel({
    super.key,
    required this.symbol,
    required this.baseCurrency,
    required this.pending,
    required this.filled,
    required this.status,
    required this.onStatus,
    required this.onCancel,
  });

  final String symbol;
  final String baseCurrency;

  /// 라운드가 없으면 null 이다.
  final OrderList? pending;
  final OrderList? filled;
  final OrderStatus status;
  final ValueChanged<OrderStatus> onStatus;
  final ValueChanged<OrderHistoryItem> onCancel;

  /// 아직 고르지 않았을 때 어느 쪽부터 보여 줄지. 기다리는 주문이 없으면 체결부터다.
  static OrderStatus defaultStatus(OrderList? pending) =>
      pending != null && pending.isLoaded && pending.items.isEmpty
      ? OrderStatus.filled
      : OrderStatus.pending;

  /// 차트 아래에 미리 보여 줄 높이. 주문이 많아도 두 줄까지만 비워 두고 나머지는 스크롤한다.
  static double peekHeight(OrderList? list) {
    final rows = math.min(list?.items.length ?? 0, 2);
    return _kHeaderHeight + (rows == 0 ? _kEmptyHeight : rows * _kRowHeight);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.tryptoColors;
    final list = status == OrderStatus.pending ? pending : filled;
    final items = list?.items ?? const <OrderHistoryItem>[];
    final pendingCount = pending?.items.length ?? 0;
    final countText = pendingCount == 0
        ? ''
        : ' $pendingCount${pending!.hasNext ? '+' : ''}';

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Transform.translate(
                offset: const Offset(-4, 0),
                child: ExchangeSegment<OrderStatus>(
                  fullWidth: false,
                  height: 54,
                  fontSize: 14.5,
                  items: [
                    SegmentItem(OrderStatus.pending, '미체결$countText'),
                    const SegmentItem(OrderStatus.filled, '체결'),
                  ],
                  value: status,
                  onChanged: onStatus,
                ),
              ),
            ),
            const SizedBox(height: 8),
            if (items.isEmpty)
              SizedBox(
                height: _kEmptyHeight,
                child: Center(
                  child: Text(
                    _emptyMessage(list),
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w500,
                      color: colors.mutedForeground,
                    ),
                  ),
                ),
              )
            else
              for (final item in items)
                _OrderRow(
                  item: item,
                  symbol: symbol,
                  baseCurrency: baseCurrency,
                  onCancel: status == OrderStatus.pending
                      ? () => onCancel(item)
                      : null,
                ),
            if (list != null && list.isLoadingMore)
              const Padding(
                padding: EdgeInsets.all(TryptoSpacing.lg),
                child: Center(
                  child: SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
              ),
            if (items.isNotEmpty && list?.error != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Text(
                  list!.error!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.negative,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  String _emptyMessage(OrderList? list) {
    if (list != null && !list.isLoaded) {
      return list.error ?? '주문 내역을 불러오는 중입니다.';
    }
    return status == OrderStatus.pending ? '미체결 주문이 없습니다.' : '체결된 주문이 없습니다.';
  }
}

class _OrderRow extends StatelessWidget {
  const _OrderRow({
    required this.item,
    required this.symbol,
    required this.baseCurrency,
    this.onCancel,
  });

  final OrderHistoryItem item;
  final String symbol;
  final String baseCurrency;
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.tryptoColors;
    // 미체결 주문은 체결가가 없다. 지정가를 대신 보여준다.
    final price = item.filledPrice ?? item.price ?? 0;
    final muted = theme.textTheme.bodySmall?.copyWith(
      fontWeight: FontWeight.w500,
      color: colors.mutedForeground,
    );

    return Container(
      constraints: const BoxConstraints(minHeight: _kRowHeight),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: colors.divider)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${item.side == Side.buy ? '매수' : '매도'} '
                  '${formatPrice(price, baseCurrency)}',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontSize: 15,
                    height: 1.4,
                  ),
                ),
                Text(
                  '${item.orderType == OrderType.market ? '시장가' : '지정가'}, '
                  '${_quantity.format(item.quantity)} $symbol',
                  style: muted,
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          if (onCancel != null)
            TextButton(
              style: TryptoButtons.link(
                context,
              ).copyWith(minimumSize: const WidgetStatePropertyAll(Size(0, 44))),
              onPressed: onCancel,
              child: const Text('취소'),
            )
          else
            Text(_time.format(item.filledAt ?? item.createdAt), style: muted),
        ],
      ),
    );
  }
}
