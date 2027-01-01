import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/api_exception.dart';
import '../../core/format/formatters.dart';
import '../../core/router/guard.dart';
import '../../core/theme/edge_border.dart';
import '../../core/theme/theme.dart';
import '../../core/theme/trypto_colors.dart';
import '../../core/widgets/exchange_segment.dart';
import '../../core/widgets/mypage_button.dart';
import '../../core/widgets/notice_card.dart';
import '../../core/widgets/theme_toggle.dart';
import '../../models/enums.dart';
import '../../models/ranking.dart';
import '../auth/auth_controller.dart';
import 'podium.dart';
import 'ranker_holdings.dart';
import 'ranking_board.dart';
import 'ranking_list.dart';

/// 기간마다 다른 말. 순위는 그 기간만큼 전의 자산과 비교해 매기므로, 라운드를 시작한 지
/// [requiredAge] 지나야 순위에 오른다.
extension _RankingPeriodText on RankingPeriod {
  String get label => switch (this) {
    RankingPeriod.daily => '일간',
    RankingPeriod.weekly => '주간',
    RankingPeriod.monthly => '월간',
  };

  String get requiredAge => switch (this) {
    RankingPeriod.daily => '하루가',
    RankingPeriod.weekly => '7일이',
    RankingPeriod.monthly => '30일이',
  };
}

/// 라우트 쿼리 값이라 무엇이든 들어올 수 있다. 알 수 없는 값은 일간으로 본다.
RankingPeriod _periodOf(String? key) => RankingPeriod.values.firstWhere(
  (period) => period.wire.toLowerCase() == key,
  orElse: () => RankingPeriod.daily,
);

/// 기간은 라우트 쿼리(`/ranking?period=weekly`)에 둔다.
class RankingPage extends ConsumerWidget {
  const RankingPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final period = _periodOf(
      GoRouterState.of(context).uri.queryParameters['period'],
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('랭킹'),
        actions: const [ThemeToggle(), MypageButton()],
      ),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(14, 4, 14, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 8,
              children: [
                Text(
                  '${period.label} 수익률 기준 순위',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w500,
                    color: context.tryptoColors.mutedForeground,
                  ),
                ),
                ExchangeSegment<RankingPeriod>(
                  tone: SegmentTone.brand,
                  height: 48,
                  track: context.tryptoColors.card,
                  fullWidth: false,
                  items: [
                    for (final period in RankingPeriod.values)
                      SegmentItem(period, period.label),
                  ],
                  value: period,
                  onChanged: (next) => context.go(
                    '${Routes.ranking}?period=${next.wire.toLowerCase()}',
                  ),
                ),
              ],
            ),
            Expanded(child: _body(context, ref, period)),
          ],
        ),
      ),
    );
  }

  Widget _body(BuildContext context, WidgetRef ref, RankingPeriod period) {
    final provider = rankingBoardProvider(period);

    Widget notice(NoticeCard card) => ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.only(top: 14),
      children: [card],
    );

    final board = ref.watch(provider);
    return board.when(
      // 실패한 뒤 다시 시도하면 불러오는 중이라고 알린다.
      skipLoadingOnRefresh: !board.hasError,
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => notice(
        NoticeCard(
          title: '랭킹을 불러오지 못했습니다',
          description: error.asApiException.userMessage,
          actionLabel: '다시 시도',
          onAction: () => ref.invalidate(provider),
        ),
      ),
      data: (board) => RefreshIndicator(
        onRefresh: () {
          ref.invalidate(rankerHoldingsProvider);
          return ref.refresh(provider.future);
        },
        child: board.entries.isEmpty
            ? notice(
                NoticeCard(
                  title: '아직 집계된 랭킹이 없습니다',
                  description: '랭킹은 매일 밤 자정에 집계됩니다.',
                  actionLabel: '거래하러 가기',
                  onAction: () => context.go(Routes.market),
                ),
              )
            : _Board(
                key: ValueKey(period),
                board: board,
                period: period,
                onLoadMore: () => ref.read(provider.notifier).loadMore(),
              ),
      ),
    );
  }
}

class _Board extends ConsumerWidget {
  const _Board({
    super.key,
    required this.board,
    required this.period,
    required this.onLoadMore,
  });

  final RankingBoard board;
  final RankingPeriod period;
  final VoidCallback onLoadMore;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final myUserId = ref.watch(
      authControllerProvider.select((auth) => auth.user?.userId),
    );
    final entries = board.entries;
    void open(RankingItem item) =>
        showRankerHoldingsSheet(context, ranker: item, period: period);

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.only(top: 14, bottom: 22),
      children: [
        Podium(entries: entries.take(3).toList(), onTap: open),
        const SizedBox(height: 18),
        RankingList(
          entries: entries.skip(3).toList(),
          myEntry: _myEntry(myUserId),
          myNotice: _myNotice,
          myUserId: myUserId,
          hasNext: board.nextCursor != null,
          more: board.more,
          onTap: open,
          onLoadMore: onLoadMore,
        ),
        const SizedBox(height: 18),
        Card(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 20, 22, 27),
            child: RankerHoldings(ranker: entries.first, period: period),
          ),
        ),
        const SizedBox(height: 18),
        _StatsCard(title: '${period.label} 통계', stats: board.stats),
      ],
    );
  }

  /// 내 순위 응답에는 userId 가 없다.
  RankingItem? _myEntry(int? myUserId) => switch (board.myRanking) {
    final mine? when myUserId != null => RankingItem(
      rank: mine.rank,
      userId: myUserId,
      nickname: mine.nickname,
      profitRate: mine.profitRate,
      tradeCount: mine.tradeCount,
    ),
    _ => null,
  };

  String? get _myNotice {
    if (board.myRanking != null) return null;
    if (board.myRankingFailed) return '내 순위를 불러오지 못했습니다.';
    return '아직 순위가 없습니다. 라운드를 시작한 지 ${period.requiredAge} 지나고 '
        '거래 기록이 있으면 순위에 오릅니다.';
  }
}

class _StatsCard extends StatelessWidget {
  const _StatsCard({required this.title, required this.stats});

  final String title;

  /// 못 받아왔으면 null.
  final RankingStats? stats;

  @override
  Widget build(BuildContext context) {
    final colors = context.tryptoColors;
    final textTheme = Theme.of(context).textTheme;
    final labelStyle = textTheme.bodyMedium?.copyWith(
      fontSize: 14.5,
      fontWeight: FontWeight.w500,
      color: colors.mutedForeground,
    );
    final stats = this.stats;

    return Card(
      color: colors.highlightSoft,
      shape: EdgeBorder(
        radius: TryptoRadius.xl,
        edgeColor: colors.highlightBorder,
        edgeWidth: 3,
        side: BorderSide(color: colors.highlightBorder),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 20, 22, 25),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              title,
              style: textTheme.titleLarge?.copyWith(fontSize: 18, height: 1.3),
            ),
            const SizedBox(height: 12),
            if (stats == null)
              Text('통계를 불러오지 못했습니다.', style: labelStyle)
            else
              for (final (i, (label, value)) in [
                (
                  '참여자',
                  Text(
                    '${formatGrouped(stats.totalParticipants)}명',
                    style: TryptoText.numeric(
                      size: 14.5,
                      weight: FontWeight.w700,
                    ),
                  ),
                ),
                ('최고 수익률', ProfitRateText(stats.maxProfitRate, size: 14.5)),
                ('평균 수익률', ProfitRateText(stats.avgProfitRate, size: 14.5)),
              ].indexed) ...[
                if (i > 0) const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(child: Text(label, style: labelStyle)),
                    value,
                  ],
                ),
              ],
          ],
        ),
      ),
    );
  }
}
