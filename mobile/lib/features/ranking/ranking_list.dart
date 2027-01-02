import 'package:flutter/material.dart';

import '../../core/format/formatters.dart';
import '../../core/theme/theme.dart';
import '../../core/theme/trypto_colors.dart';
import '../../core/widgets/user_avatar.dart';
import '../../models/cursor_page.dart';
import '../../models/ranking.dart';

const double _rankWidth = 44;

/// 너비가 360 인 폰에서도 열 글자쯤 되는 닉네임이 잘리지 않게 좁은 폰은 간격과 그림을 줄인다.
bool _isNarrow(BuildContext context) => MediaQuery.sizeOf(context).width < 390;

/// 아주 좁은 폰에서는 그림보다 이름이 보이는 게 낫다.
bool _isTiny(BuildContext context) => MediaQuery.sizeOf(context).width < 340;

double _endPadding(BuildContext context) => _isNarrow(context) ? 12 : 18;

/// 시상대에 오른 사람을 뺀 순위표. 내 순위는 맨 위에 붙여 둔다.
class RankingList extends StatelessWidget {
  const RankingList({
    super.key,
    required this.entries,
    required this.myEntry,
    required this.myNotice,
    required this.myUserId,
    required this.hasNext,
    required this.more,
    required this.onTap,
    required this.onLoadMore,
  });

  final List<RankingItem> entries;
  final RankingItem? myEntry;

  /// 내 순위를 보여 줄 수 없을 때 그 자리에 적는 말.
  final String? myNotice;
  final int? myUserId;
  final bool hasNext;
  final LoadMoreStatus more;
  final ValueChanged<RankingItem> onTap;
  final VoidCallback onLoadMore;

  @override
  Widget build(BuildContext context) {
    final colors = context.tryptoColors;
    final textTheme = Theme.of(context).textTheme;
    final headStyle = textTheme.labelMedium?.copyWith(
      fontSize: 12.5,
      fontWeight: FontWeight.w600,
      color: colors.subtleForeground,
    );
    final myNotice = this.myNotice;
    final myEntry = this.myEntry;
    // 내 순위가 바로 아래 첫 줄이면 같은 줄을 두 번 적지 않는다.
    final pinned =
        myEntry != null && myEntry.userId != entries.firstOrNull?.userId
        ? myEntry
        : null;

    Widget row(RankingItem item) => _RankingRow(
      item: item,
      isMe: item.userId == myUserId,
      onTap: () => onTap(item),
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 18, 14, 17),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (myNotice != null)
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 14,
                ),
                decoration: BoxDecoration(
                  color: colors.accent,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Text(
                  myNotice,
                  style: textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w500,
                    color: colors.mutedForeground,
                  ),
                ),
              ),
            if (pinned != null || entries.isNotEmpty)
              Padding(
                padding: EdgeInsets.only(
                  bottom: 8,
                  right: _endPadding(context),
                ),
                child: Row(
                  children: [
                    SizedBox(
                      width: _rankWidth,
                      child: Text(
                        '순위',
                        textAlign: TextAlign.center,
                        style: headStyle,
                      ),
                    ),
                    Expanded(child: Text('닉네임', style: headStyle)),
                    Text('수익률', style: headStyle),
                  ],
                ),
              ),
            if (pinned != null) row(pinned),
            for (final (i, entry) in entries.indexed) ...[
              if (i > 0 || pinned != null) const Divider(height: 1),
              row(entry),
            ],
            if (hasNext)
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 12, 4, 0),
                child: OutlinedButton(
                  style: const ButtonStyle(
                    minimumSize: WidgetStatePropertyAll(Size(0, 50)),
                  ),
                  onPressed: more == LoadMoreStatus.loading ? null : onLoadMore,
                  child: Text(
                    more == LoadMoreStatus.loading ? '불러오는 중' : '랭킹 더보기',
                  ),
                ),
              ),
            if (more == LoadMoreStatus.failed)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  '순위를 더 불러오지 못했습니다.',
                  textAlign: TextAlign.center,
                  style: textTheme.bodySmall?.copyWith(color: colors.negative),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _RankingRow extends StatelessWidget {
  const _RankingRow({
    required this.item,
    required this.isMe,
    required this.onTap,
  });

  final RankingItem item;
  final bool isMe;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.tryptoColors;
    final textTheme = Theme.of(context).textTheme;
    final isNarrow = _isNarrow(context);

    return Material(
      color: isMe ? colors.accent : Colors.transparent,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 60),
          child: Padding(
            padding: EdgeInsets.only(right: _endPadding(context)),
            child: Row(
              children: [
                SizedBox(
                  width: _rankWidth,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '${item.rank}',
                      style: textTheme.titleLarge?.copyWith(
                        fontSize: 17,
                        color: isMe ? null : colors.mutedForeground,
                      ),
                    ),
                  ),
                ),
                if (!_isTiny(context)) ...[
                  UserAvatar(
                    userId: isMe ? null : item.userId,
                    size: isNarrow ? 32 : 42,
                  ),
                  SizedBox(width: isNarrow ? 8 : 11),
                ],
                Expanded(
                  child: Row(
                    children: [
                      Flexible(
                        child: Text(
                          item.nickname,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.labelLarge?.copyWith(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (isMe) ...[
                        SizedBox(width: isNarrow ? 8 : 11),
                        const _MeBadge(),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                ProfitRateText(item.profitRate, size: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MeBadge extends StatelessWidget {
  const _MeBadge();

  @override
  Widget build(BuildContext context) {
    final colors = context.tryptoColors;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
      decoration: BoxDecoration(
        color: colors.brand,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        '나',
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
          fontWeight: FontWeight.w700,
          color: colors.onBrand,
        ),
      ),
    );
  }
}

/// 올랐으면 초록, 내렸으면 빨강으로 적는 수익률. 퍼센트 값 그대로 받는다.
class ProfitRateText extends StatelessWidget {
  const ProfitRateText(this.percent, {super.key, required this.size});

  final double percent;
  final double size;

  @override
  Widget build(BuildContext context) => Text(
    formatProfitPercent(percent),
    maxLines: 1,
    style: TryptoText.numeric(
      size: size,
      weight: FontWeight.w700,
      // 0.00% 로 적히는 값에는 색을 입히지 않는다.
      color: context.profitColor(double.parse(percent.toStringAsFixed(2))),
    ),
  );
}
