import 'package:flutter/foundation.dart';

import '../../core/api/api_exception.dart';
import '../../models/enums.dart';
import '../../models/order.dart';
import 'order_repository.dart';
import 'order_target.dart';

const int _kPageSize = 20;

/// 한 코인의 주문 목록 하나(미체결 또는 체결). 체결 반영은 REST 재조회다(사양서 §4.4.8).
class OrderList extends ChangeNotifier {
  OrderList({
    required this.repository,
    required this.target,
    required this.status,
  });

  final OrderRepository repository;
  final OrderTarget target;
  final OrderStatus status;

  List<OrderHistoryItem> items = const [];
  bool hasNext = false;

  /// 한 번이라도 답을 받았는가.
  bool isLoaded = false;
  bool isLoadingMore = false;
  String? error;

  int? _cursor;

  /// 먼저 보낸 요청이 늦게 돌아올 수 있다. 마지막으로 보낸 요청의 답만 쓴다.
  int _generation = 0;
  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  Future<void> reload() => _load(cursor: null);

  Future<void> loadMore() async {
    if (!hasNext || isLoadingMore) return;
    isLoadingMore = true;
    notifyListeners();
    await _load(cursor: _cursor);
  }

  void remove(int orderId) {
    items = [
      for (final order in items)
        if (order.orderId != orderId) order,
    ];
    notifyListeners();
  }

  Future<void> _load({required int? cursor}) async {
    final generation = ++_generation;
    try {
      final page = await repository.getOrderHistory(
        walletId: target.walletId,
        exchangeCoinId: target.exchangeCoinId,
        status: status,
        cursorOrderId: cursor,
        size: _kPageSize,
      );
      if (_disposed || generation != _generation) return;
      items = cursor == null ? page.content : [...items, ...page.content];
      _cursor = page.nextCursor;
      hasNext = page.hasNext;
      isLoaded = true;
      error = null;
    } on ApiException catch (cause) {
      if (_disposed || generation != _generation) return;
      error = cause.userMessage;
    }
    isLoadingMore = false;
    notifyListeners();
  }
}
