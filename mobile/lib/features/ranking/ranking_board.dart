import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_exception.dart';
import '../../models/enums.dart';
import '../../models/ranking.dart';
import 'ranking_repository.dart';

const int _pageSize = 20;

/// 보유 코인을 볼 수 있는 마지막 순위.
const int maxViewableRank = 100;

enum LoadMoreStatus { idle, loading, failed }

/// 한 기간의 순위표와 통계, 내 순위.
class RankingBoard {
  const RankingBoard({
    required this.entries,
    required this.nextCursor,
    required this.stats,
    required this.myRanking,
    required this.myRankingFailed,
    this.more = LoadMoreStatus.idle,
  });

  final List<RankingItem> entries;

  /// 더 볼 순위가 없으면 null.
  final int? nextCursor;

  /// 못 받아왔으면 null.
  final RankingStats? stats;

  /// 아직 순위가 없거나 못 받아왔으면 null. 둘은 [myRankingFailed] 로 가른다.
  final MyRanking? myRanking;
  final bool myRankingFailed;
  final LoadMoreStatus more;

  RankingBoard _withMore(LoadMoreStatus more) => _copy(more: more);

  RankingBoard _append(List<RankingItem> next, int? cursor) =>
      _copy(entries: [...entries, ...next], nextCursor: cursor);

  RankingBoard _copy({
    List<RankingItem>? entries,
    int? nextCursor,
    LoadMoreStatus more = LoadMoreStatus.idle,
  }) => RankingBoard(
    entries: entries ?? this.entries,
    nextCursor: entries == null ? this.nextCursor : nextCursor,
    stats: stats,
    myRanking: myRanking,
    myRankingFailed: myRankingFailed,
    more: more,
  );
}

/// 통계나 내 순위만 못 받아오면 순위표는 그대로 보여 준다.
class RankingBoardController
    extends AutoDisposeFamilyAsyncNotifier<RankingBoard, RankingPeriod> {
  /// 다시 받거나 화면이 닫히면 바뀐다. 그 전에 보낸 더보기의 답을 버리는 데 쓴다.
  Object? _session;

  @override
  Future<RankingBoard> build(RankingPeriod arg) async {
    final session = _session = Object();
    ref.onDispose(() {
      if (identical(_session, session)) _session = null;
    });

    final repository = ref.watch(rankingRepositoryProvider);
    final page = repository.getRankings(period: arg, size: _pageSize);
    final stats = _optional(repository.getStats(arg));
    final myRanking = _optional(repository.getMyRanking(arg));

    final first = await page;
    final (loadedStats, _) = await stats;
    final (loadedMyRanking, myRankingFailed) = await myRanking;
    return RankingBoard(
      entries: first.content,
      nextCursor: first.hasNext ? first.nextCursor : null,
      stats: loadedStats,
      myRanking: loadedMyRanking,
      myRankingFailed: myRankingFailed,
    );
  }

  Future<void> loadMore() async {
    final board = state.valueOrNull;
    final cursor = board?.nextCursor;
    if (board == null ||
        cursor == null ||
        board.more == LoadMoreStatus.loading) {
      return;
    }

    final session = _session;
    state = AsyncData(board._withMore(LoadMoreStatus.loading));
    RankingBoard next;
    try {
      final page = await ref
          .read(rankingRepositoryProvider)
          .getRankings(period: arg, cursorRank: cursor, size: _pageSize);
      next = board._append(page.content, page.hasNext ? page.nextCursor : null);
    } on ApiException {
      next = board._withMore(LoadMoreStatus.failed);
    }
    if (session != null && identical(session, _session)) {
      state = AsyncData(next);
    }
  }

  /// 값과 실패했는지를 함께 돌려준다.
  Future<(T?, bool)> _optional<T>(Future<T> request) async {
    try {
      return (await request, false);
    } on ApiException {
      return (null, true);
    }
  }
}

final rankingBoardProvider = AsyncNotifierProvider.autoDispose
    .family<RankingBoardController, RankingBoard, RankingPeriod>(
      RankingBoardController.new,
    );

/// 랭커가 가진 코인. 비율이 큰 것부터 늘어놓는다.
final rankerHoldingsProvider = FutureProvider.autoDispose
    .family<List<RankerHolding>, ({int userId, RankingPeriod period})>((
      ref,
      ranker,
    ) async {
      final portfolio = await ref
          .watch(rankingRepositoryProvider)
          .getRankerPortfolio(userId: ranker.userId, period: ranker.period);
      return [...portfolio.holdings]
        ..sort((a, b) => b.assetRatio.compareTo(a.assetRatio));
    });
