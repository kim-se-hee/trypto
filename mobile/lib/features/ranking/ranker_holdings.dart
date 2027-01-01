import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_exception.dart';
import '../../core/constants/exchanges.dart';
import '../../core/theme/trypto_colors.dart';
import '../../core/widgets/coin_icon.dart';
import '../../core/widgets/user_avatar.dart';
import '../../models/enums.dart';
import '../../models/ranking.dart';
import '../auth/auth_controller.dart';
import 'ranking_board.dart';
import 'ranking_list.dart';

Future<void> showRankerHoldingsSheet(
  BuildContext context, {
  required RankingItem ranker,
  required RankingPeriod period,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  // 아래 메뉴까지 덮는다.
  useRootNavigator: true,
  useSafeArea: true,
  builder: (context) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 20),
      child: RankerHoldings(ranker: ranker, period: period),
    ),
  ),
);

/// 랭커가 가진 코인과 그 비율. 수량과 금액은 공개하지 않는다.
class RankerHoldings extends ConsumerWidget {
  const RankerHoldings({super.key, required this.ranker, required this.period});

  final RankingItem ranker;
  final RankingPeriod period;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final myUserId = ref.watch(
      authControllerProvider.select((auth) => auth.user?.userId),
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            UserAvatar(
              userId: ranker.userId == myUserId ? null : ranker.userId,
              size: 46,
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    ranker.nickname,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.titleLarge?.copyWith(
                      fontSize: 16,
                      height: 1.3,
                    ),
                  ),
                  Text(
                    '${ranker.rank}위가 가진 코인',
                    style: textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w500,
                      color: context.tryptoColors.mutedForeground,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _body(ref),
      ],
    );
  }

  Widget _body(WidgetRef ref) {
    if (ranker.rank > maxViewableRank) {
      return const _Notice('보유 코인은 $maxViewableRank위까지 공개됩니다.');
    }

    final provider = rankerHoldingsProvider((
      userId: ranker.userId,
      period: period,
    ));
    return ref
        .watch(provider)
        .when(
          // 다시 시도를 눌렀을 때 불러오는 중이라고 알린다.
          skipLoadingOnRefresh: false,
          loading: () => const _Notice('보유 코인을 불러오는 중입니다.'),
          error: (error, _) =>
              error.asApiException.isCode(ErrorCodes.roundNotActive)
              ? const _Notice('진행 중인 라운드가 없습니다.')
              : _Notice(
                  '보유 코인을 불러오지 못했습니다.',
                  onRetry: () => ref.invalidate(provider),
                ),
          data: (holdings) => holdings.isEmpty
              ? const _Notice('보유한 코인이 없습니다.')
              : _HoldingRows(holdings),
        );
  }
}

class _Notice extends StatelessWidget {
  const _Notice(this.message, {this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final onRetry = this.onRetry;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Column(
        children: [
          Text(
            message,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w500,
              color: context.tryptoColors.mutedForeground,
            ),
          ),
          if (onRetry != null) ...[
            const SizedBox(height: 14),
            OutlinedButton(onPressed: onRetry, child: const Text('다시 시도')),
          ],
        ],
      ),
    );
  }
}

class _HoldingRows extends StatelessWidget {
  const _HoldingRows(this.holdings);

  final List<RankerHolding> holdings;

  static const double _gap = 11;

  @override
  Widget build(BuildContext context) {
    final colors = context.tryptoColors;
    final textTheme = Theme.of(context).textTheme;
    final headStyle = textTheme.labelMedium?.copyWith(
      fontWeight: FontWeight.w600,
      color: colors.mutedForeground,
    );
    final largest = holdings.first.assetRatio;

    TableRow line({
      required Widget icon,
      required Widget ratio,
      required Widget profit,
      required double bottom,
    }) => TableRow(
      children: [
        for (final cell in [
          icon,
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: _gap),
            child: ratio,
          ),
          Align(
            alignment: Alignment.centerRight,
            widthFactor: 1,
            child: profit,
          ),
        ])
          Padding(
            padding: EdgeInsets.only(bottom: bottom),
            child: cell,
          ),
      ],
    );

    return Table(
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      columnWidths: const {
        0: FixedColumnWidth(30),
        1: FlexColumnWidth(),
        2: MaxColumnWidth(FixedColumnWidth(59), IntrinsicColumnWidth()),
      },
      children: [
        line(
          icon: const SizedBox.shrink(),
          ratio: Text('비율', textAlign: TextAlign.right, style: headStyle),
          profit: Text('수익률', style: headStyle),
          bottom: 5,
        ),
        for (final (i, holding) in holdings.indexed)
          line(
            icon: CoinIcon(symbol: holding.coinSymbol),
            ratio: _RatioBar(
              holding: holding,
              fraction: largest > 0 ? holding.assetRatio / largest : 0,
            ),
            profit: ProfitRateText(holding.profitRate, size: 13.5),
            bottom: i == holdings.length - 1 ? 0 : 14,
          ),
      ],
    );
  }
}

class _RatioBar extends StatelessWidget {
  const _RatioBar({required this.holding, required this.fraction});

  final RankerHolding holding;

  /// 가장 많이 가진 코인을 1 로 본 길이.
  final double fraction;

  @override
  Widget build(BuildContext context) {
    final colors = context.tryptoColors;
    final textTheme = Theme.of(context).textTheme;
    final strong = textTheme.labelLarge?.copyWith(
      fontSize: 13.5,
      fontWeight: FontWeight.w700,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Flexible(
                    child: Text(
                      holding.coinSymbol,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: strong,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    // 서버는 거래소를 UPBIT 처럼 영문으로 준다.
                    ExchangeIds.byCandleCode(holding.exchangeName)?.name ??
                        holding.exchangeName,
                    style: textTheme.labelMedium?.copyWith(
                      fontSize: 12.5,
                      color: colors.mutedForeground,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Text('${holding.assetRatio.toStringAsFixed(1)}%', style: strong),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: ColoredBox(
            color: colors.muted,
            child: FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: fraction.clamp(0, 1).toDouble(),
              child: Container(
                height: 10,
                decoration: BoxDecoration(
                  color: colors.primary,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
