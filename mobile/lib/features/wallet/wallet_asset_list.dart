import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/format/formatters.dart';
import '../../core/theme/trypto_colors.dart';
import '../../core/widgets/coin_icon.dart';
import '../market/coin_search_field.dart';
import 'wallet_assets.dart';

const double _rowHeight = 66;

/// 거래소에 상장된 모든 코인. 수백 개라 카드 안에서 따로 스크롤하고, 그 아래의 이체 내역이
/// 함께 보이게 높이를 남긴다.
class WalletAssetList extends StatefulWidget {
  const WalletAssetList({
    super.key,
    required this.snapshot,
    required this.openCoinId,
    required this.visibleRows,
    required this.onTap,
  });

  final WalletSnapshot snapshot;

  /// 출금 창이 열려 있는 코인.
  final int? openCoinId;

  /// 한 번에 보이는 줄 수. 끝의 반 줄은 아래에 더 있다는 표시다.
  final double visibleRows;
  final ValueChanged<WalletAsset> onTap;

  @override
  State<WalletAssetList> createState() => _WalletAssetListState();
}

class _WalletAssetListState extends State<WalletAssetList> {
  final TextEditingController _search = TextEditingController();
  bool _excludesSmall = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  /// 목록 끝에서 더 밀면 화면 전체를 이어서 스크롤한다.
  bool _passToPage(OverscrollNotification notification) {
    final page = Scrollable.maybeOf(context)?.position;
    if (page == null || notification.depth != 0) return false;
    page.jumpTo(
      (page.pixels + notification.overscroll).clamp(
        page.minScrollExtent,
        page.maxScrollExtent,
      ),
    );
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.tryptoColors;
    final textTheme = Theme.of(context).textTheme;
    final assets = visibleAssets(
      widget.snapshot,
      query: _search.text,
      excludesSmall: _excludesSmall,
    );
    final headStyle = textTheme.labelMedium?.copyWith(
      fontSize: 12.5,
      fontWeight: FontWeight.w600,
      color: colors.subtleForeground,
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(7, 13, 7, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '자산 목록',
                      style: textTheme.titleMedium?.copyWith(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  _SmallAmountToggle(
                    isOn: _excludesSmall,
                    onTap: () =>
                        setState(() => _excludesSmall = !_excludesSmall),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 10),
              child: CoinSearchField(
                controller: _search,
                hintText: '코인 검색',
                onChanged: (_) => setState(() {}),
              ),
            ),
            if (assets.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 56),
                child: Text(
                  _search.text.trim().isEmpty
                      ? '보여 줄 코인이 없습니다.'
                      : '검색 결과가 없습니다.',
                  textAlign: TextAlign.center,
                  style: textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w500,
                    color: colors.mutedForeground,
                  ),
                ),
              )
            else ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
                child: Row(
                  children: [
                    Expanded(child: Text('코인', style: headStyle)),
                    Text('보유수량', style: headStyle),
                  ],
                ),
              ),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: widget.visibleRows * _rowHeight,
                ),
                child: NotificationListener<OverscrollNotification>(
                  onNotification: _passToPage,
                  child: ScrollConfiguration(
                    // 화면 스크롤로 이어지므로 끝에 닿았다는 효과는 내지 않는다.
                    behavior: ScrollConfiguration.of(
                      context,
                    ).copyWith(overscroll: false),
                    child: ListView.builder(
                      // 줄이 적으면 그만큼만 차지한다. 줄 높이가 고정이라 자식을 재지 않는다.
                      shrinkWrap: assets.length <= widget.visibleRows,
                      primary: false,
                      padding: EdgeInsets.zero,
                      // 끝에서 더 민 만큼을 알려 주는 것은 이 방식뿐이다.
                      physics: const ClampingScrollPhysics(),
                      itemExtent: _rowHeight,
                      itemCount: assets.length,
                      itemBuilder: (context, index) => _AssetRow(
                        asset: assets[index],
                        baseCurrency: widget.snapshot.baseCurrency,
                        isOpen: assets[index].coinId == widget.openCoinId,
                        onTap: () => widget.onTap(assets[index]),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SmallAmountToggle extends StatelessWidget {
  const _SmallAmountToggle({required this.isOn, required this.onTap});

  final bool isOn;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.tryptoColors;

    return Semantics(
      checked: isOn,
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          height: 44,
          child: Row(
            spacing: 8,
            children: [
              Container(
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  color: isOn ? colors.brand : null,
                  border: Border.all(
                    color: isOn ? colors.brand : colors.subtleForeground,
                    width: 2,
                  ),
                  borderRadius: BorderRadius.circular(7),
                ),
                child: isOn
                    ? Icon(LucideIcons.check, size: 14, color: colors.onBrand)
                    : null,
              ),
              Text(
                '소액 제외',
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  fontSize: 13.5,
                  color: isOn ? colors.foreground : colors.mutedForeground,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AssetRow extends StatelessWidget {
  const _AssetRow({
    required this.asset,
    required this.baseCurrency,
    required this.isOpen,
    required this.onTap,
  });

  final WalletAsset asset;
  final String baseCurrency;
  final bool isOpen;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.tryptoColors;
    final textTheme = Theme.of(context).textTheme;
    final strong = textTheme.labelLarge?.copyWith(
      fontSize: 15,
      height: 1.3,
      fontWeight: FontWeight.w700,
    );
    final sub = textTheme.bodySmall?.copyWith(
      fontSize: 12.5,
      height: 1.3,
      fontWeight: FontWeight.w500,
      color: colors.subtleForeground,
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Material(
        color: isOpen ? colors.accent : Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Row(
              children: [
                // 아주 좁은 폰에서는 아이콘보다 이름이 보이는 게 낫다.
                if (MediaQuery.sizeOf(context).width >= 340) ...[
                  CoinIcon(symbol: asset.symbol, size: 36),
                  const SizedBox(width: 11),
                ],
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        asset.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: strong,
                      ),
                      Text(
                        asset.symbol,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: sub,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                ConstrainedBox(
                  // 이름 자리는 늘 남긴다. 수량이 그보다 길면 글자를 줄인다.
                  constraints: BoxConstraints(
                    maxWidth: MediaQuery.sizeOf(context).width * .5,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (final line in [
                        Text(
                          asset.isHeld
                              ? formatQuantityShort(asset.quantity)
                              : '—',
                          style: strong?.copyWith(fontWeight: FontWeight.w600),
                        ),
                        if (asset.isHeld)
                          Text(
                            formatFiatEstimate(asset.value, baseCurrency),
                            style: sub,
                          ),
                        if (asset.locked > 0)
                          Row(
                            children: [
                              Text(
                                '사용 가능 ${formatQuantityShort(asset.available)}',
                                style: sub,
                              ),
                              const SizedBox(width: 9),
                              Icon(
                                LucideIcons.lock,
                                size: 12,
                                color: colors.subtleForeground,
                                semanticLabel: '잠금',
                              ),
                              const SizedBox(width: 4),
                              Text(
                                formatQuantityShort(asset.locked),
                                style: sub,
                              ),
                            ],
                          ),
                      ])
                        FittedBox(fit: BoxFit.scaleDown, child: line),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
