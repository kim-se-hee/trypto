import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_exception.dart';
import '../../core/constants/exchanges.dart';
import '../../core/router/guard.dart';
import '../../core/widgets/notice_card.dart';
import '../../models/cursor_page.dart';
import '../../models/enums.dart';
import '../../models/round.dart';
import '../round/round_wallet_view.dart';
import 'transfer_history.dart';
import 'transfer_history_card.dart';
import 'wallet_asset_list.dart';
import 'wallet_assets.dart';
import 'wallet_summary_card.dart';
import 'withdraw_sheet.dart';

/// 이체 내역의 끝이 이만큼 남으면 다음 내역을 미리 받는다.
const double _loadMoreExtent = 400;

/// 라운드의 지갑마다 총 자산, 자산 목록, 이체 내역을 보여 준다. 코인을 누르면 출금 창이 올라온다.
class WalletPage extends ConsumerStatefulWidget {
  const WalletPage({super.key});

  @override
  ConsumerState<WalletPage> createState() => _WalletPageState();
}

class _WalletPageState extends ConsumerState<WalletPage> with RoundWalletView {
  /// 거래소를 옮겨도 숨긴 채로 둔다.
  bool _isAmountVisible = true;
  TransferType _filter = TransferType.all;

  /// 출금 창이 열려 있는 코인. 빠르게 두 번 눌러도 창이 하나만 뜨게 하는 데도 쓴다.
  int? _openCoinId;

  WalletKey _keyOf(RoundWallet wallet) =>
      (exchangeId: wallet.exchangeId, walletId: wallet.walletId);

  @override
  Set<String> heldSymbols(RoundWallet wallet) =>
      ref
          .read(walletSnapshotProvider(_keyOf(wallet)))
          .valueOrNull
          ?.heldSymbols ??
      const {};

  @override
  void refetch(RoundWallet wallet) {
    final snapshot = walletSnapshotProvider(_keyOf(wallet));
    final history = transferHistoryProvider((
      walletId: wallet.walletId,
      filter: _filter,
    ));
    // 처음 보는 거래소면 이미 받는 중이다. 두 번 받지 않는다.
    if (!ref.read(snapshot).isLoading) ref.invalidate(snapshot);
    if (!ref.read(history).isLoading) ref.invalidate(history);
  }

  Future<void> _openWithdrawSheet(
    RoundWalletSelection selection,
    WalletAsset asset,
  ) async {
    if (_openCoinId != null) return;
    setState(() => _openCoinId = asset.coinId);

    final key = _keyOf(selection.wallet);
    await showWithdrawSheet(
      context,
      round: selection.round,
      from: key,
      asset: asset,
      onWithdrawn: (transfer, amount) {
        if (!mounted) return;
        ref
            .read(walletSnapshotProvider(key).notifier)
            .withdraw(transfer.coinId, amount);
        ref
            .read(
              transferHistoryProvider((
                walletId: key.walletId,
                filter: _filter,
              )).notifier,
            )
            .addWithdrawal(transfer);
      },
    );
    if (mounted) setState(() => _openCoinId = null);
  }

  @override
  Widget build(BuildContext context) => RoundWalletScaffold(
    title: '입출금',
    route: Routes.wallet,
    noRoundDescription: '라운드를 시작하면 거래소별 잔고가 여기에 나옵니다.',
    selection: watchSelection(),
    builder: _body,
  );

  Widget _body(RoundWalletSelection selection) {
    final wallet = selection.wallet;
    final snapshotProvider = walletSnapshotProvider(_keyOf(wallet));
    final historyProvider = transferHistoryProvider((
      walletId: wallet.walletId,
      filter: _filter,
    ));
    final snapshot = ref.watch(snapshotProvider);
    final history = ref.watch(historyProvider);
    void loadMore() => ref.read(historyProvider.notifier).loadMore();

    return snapshot.when(
      // 실패한 뒤 다시 시도하면 불러오는 중이라고 알린다.
      skipLoadingOnRefresh: !snapshot.hasError,
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => ListView(
        padding: const EdgeInsets.only(top: 12),
        children: [
          NoticeCard(
            title: '잔고를 불러오지 못했습니다',
            description: error.asApiException.userMessage,
            actionLabel: '다시 시도',
            onAction: () => ref.invalidate(snapshotProvider),
          ),
        ],
      ),
      data: (snapshot) => RefreshIndicator(
        onRefresh: () {
          ref.invalidate(historyProvider);
          return ref.refresh(snapshotProvider.future);
        },
        child: NotificationListener<ScrollUpdateNotification>(
          onNotification: (notification) {
            // 안쪽 자산 목록의 스크롤은 깊이가 0 이 아니다.
            if (notification.depth == 0 &&
                notification.metrics.extentAfter < _loadMoreExtent &&
                history.valueOrNull?.more == LoadMoreStatus.idle) {
              loadMore();
            }
            return false;
          },
          child: LayoutBuilder(
            builder: (context, constraints) => ListView(
              // 거래소를 옮기면 검색과 스크롤을 처음으로 돌린다.
              key: ValueKey(wallet.walletId),
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.only(top: 12, bottom: 16),
              children: [
                ValueListenableBuilder(
                  valueListenable: livePrices,
                  builder: (context, prices, _) => WalletSummaryCard(
                    snapshot: snapshot.withPrices(prices),
                    exchangeName: ExchangeIds.byId(wallet.exchangeId)!.name,
                    isAmountVisible: _isAmountVisible,
                    onToggleAmount: () =>
                        setState(() => _isAmountVisible = !_isAmountVisible),
                  ),
                ),
                const SizedBox(height: 12),
                ValueListenableBuilder(
                  valueListenable: livePrices,
                  builder: (context, prices, _) => WalletAssetList(
                    snapshot: snapshot.withPrices(prices),
                    openCoinId: _openCoinId,
                    visibleRows: _visibleRows(constraints.maxHeight),
                    onTap: (asset) => _openWithdrawSheet(selection, asset),
                  ),
                ),
                const SizedBox(height: 12),
                TransferHistoryCard(
                  history: history,
                  filter: _filter,
                  walletNames: {
                    for (final wallet in selection.round.wallets)
                      if (ExchangeIds.byId(wallet.exchangeId)
                          case final exchange?)
                        wallet.walletId: exchange.name,
                  },
                  onFilter: (filter) => setState(() => _filter = filter),
                  onRetry: () => ref.invalidate(historyProvider),
                  onLoadMore: loadMore,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// 목록 카드를 화면에 꽉 차게 올려도 아래 이체 내역의 머리가 보이도록 줄 수를 정한다.
  double _visibleRows(double viewportHeight) =>
      ((viewportHeight - 230) / 66).floor().clamp(3, 5) + .5;
}
