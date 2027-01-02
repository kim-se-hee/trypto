import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_exception.dart';
import '../../models/cursor_page.dart';
import '../../models/enums.dart';
import '../../models/transfer.dart';
import 'transfer_repository.dart';

const int _pageSize = 20;

class TransferHistory {
  const TransferHistory({
    required this.items,
    required this.nextCursor,
    this.more = LoadMoreStatus.idle,
  });

  /// 최근 것부터 늘어놓는다.
  final List<TransferHistoryItem> items;

  /// 더 볼 내역이 없으면 null.
  final int? nextCursor;
  final LoadMoreStatus more;

  TransferHistory _withMore(LoadMoreStatus more) =>
      TransferHistory(items: items, nextCursor: nextCursor, more: more);
}

typedef TransferHistoryKey = ({int walletId, TransferType filter});

/// 한 지갑의 이체 내역. 거르기를 바꾸면 그 종류만 서버에서 새로 받는다.
class TransferHistoryController
    extends
        AutoDisposeFamilyAsyncNotifier<TransferHistory, TransferHistoryKey> {
  /// 다시 받거나 화면이 닫히면 바뀐다. 그 전에 보낸 이어 받기의 답을 버리는 데 쓴다.
  Object? _session;

  @override
  Future<TransferHistory> build(TransferHistoryKey arg) async {
    final session = _session = Object();
    ref.onDispose(() {
      if (identical(_session, session)) _session = null;
    });

    final page = await _fetch();
    return TransferHistory(
      items: page.content,
      nextCursor: page.hasNext ? page.nextCursor : null,
    );
  }

  Future<void> loadMore() async {
    final history = state.valueOrNull;
    final cursor = history?.nextCursor;
    if (history == null ||
        cursor == null ||
        history.more == LoadMoreStatus.loading) {
      return;
    }

    final session = _session;
    state = AsyncData(history._withMore(LoadMoreStatus.loading));
    CursorPage<TransferHistoryItem>? page;
    try {
      page = await _fetch(cursor);
    } on ApiException {
      page = null;
    }

    // 기다리는 사이 새 출금이 맨 앞에 들어왔을 수 있어 지금 목록 뒤에 붙인다.
    final current = state.valueOrNull;
    if (session == null || !identical(session, _session) || current == null) {
      return;
    }
    state = AsyncData(
      page == null
          ? current._withMore(LoadMoreStatus.failed)
          : TransferHistory(
              items: [...current.items, ...page.content],
              nextCursor: page.hasNext ? page.nextCursor : null,
            ),
    );
  }

  /// 방금 마친 출금을 맨 앞에 넣는다. 입금만 보고 있으면 아무것도 하지 않는다.
  void addWithdrawal(TransferHistoryItem item) {
    final history = state.valueOrNull;
    if (history == null || arg.filter == TransferType.deposit) return;
    state = AsyncData(
      TransferHistory(
        items: [item, ...history.items],
        nextCursor: history.nextCursor,
        more: history.more,
      ),
    );
  }

  Future<CursorPage<TransferHistoryItem>> _fetch([int? cursor]) => ref
      .read(transferRepositoryProvider)
      .getTransferHistory(
        walletId: arg.walletId,
        type: arg.filter == TransferType.all ? null : arg.filter,
        cursorTransferId: cursor,
        size: _pageSize,
      );
}

final transferHistoryProvider = AsyncNotifierProvider.autoDispose
    .family<TransferHistoryController, TransferHistory, TransferHistoryKey>(
      TransferHistoryController.new,
    );
