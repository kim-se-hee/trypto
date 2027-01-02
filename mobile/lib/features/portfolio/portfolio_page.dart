import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/api_exception.dart';
import '../../core/constants/exchanges.dart';
import '../../core/router/guard.dart';
import '../../core/widgets/notice_card.dart';
import '../../models/round.dart';
import '../round/round_wallet_view.dart';
import 'asset_summary_card.dart';
import 'donut.dart';
import 'donut_chart.dart';
import 'holding_list.dart';
import 'portfolio_repository.dart';
import 'portfolio_summary.dart';

/// 라운드의 지갑마다 총 보유자산, 보유 코인, 자산 구성을 보여 준다.
class PortfolioPage extends ConsumerStatefulWidget {
  const PortfolioPage({super.key});

  @override
  ConsumerState<PortfolioPage> createState() => _PortfolioPageState();
}

class _PortfolioPageState extends ConsumerState<PortfolioPage>
    with RoundWalletView {
  @override
  Set<String> heldSymbols(RoundWallet wallet) {
    final portfolio = ref.read(portfolioProvider(wallet.walletId)).valueOrNull;
    return {...?portfolio?.holdings.map((holding) => holding.coinSymbol)};
  }

  @override
  void refetch(RoundWallet wallet) =>
      ref.invalidate(portfolioProvider(wallet.walletId));

  @override
  Widget build(BuildContext context) => RoundWalletScaffold(
    title: '포트폴리오',
    route: Routes.portfolio,
    noRoundDescription: '라운드를 시작하면 산 코인이 여기에 나옵니다.',
    selection: watchSelection(),
    builder: (selection) => _body(selection.wallet),
  );

  Widget _body(RoundWallet wallet) {
    final provider = portfolioProvider(wallet.walletId);

    return ref
        .watch(provider)
        .when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => ListView(
            padding: const EdgeInsets.only(top: 12),
            children: [
              NoticeCard(
                title: '포트폴리오를 불러오지 못했습니다',
                description: error.asApiException.userMessage,
                actionLabel: '다시 시도',
                onAction: () => ref.invalidate(provider),
              ),
            ],
          ),
          data: (holdings) => RefreshIndicator(
            onRefresh: () => ref.refresh(provider.future),
            child: ValueListenableBuilder(
              valueListenable: livePrices,
              builder: (context, livePrices, _) => _Content(
                // 거래소를 옮기면 정렬과 고른 조각을 처음으로 돌린다.
                key: ValueKey(wallet.walletId),
                summary: PortfolioSummary.of(holdings, livePrices: livePrices),
                exchange: ExchangeIds.byId(wallet.exchangeId)!,
              ),
            ),
          ),
        );
  }
}

class _Content extends StatelessWidget {
  const _Content({super.key, required this.summary, required this.exchange});

  final PortfolioSummary summary;
  final Exchange exchange;

  @override
  Widget build(BuildContext context) {
    final slices = buildDonutSlices(summary);

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.only(top: 12, bottom: 16),
      children: [
        AssetSummaryCard(summary: summary),
        const SizedBox(height: 12),
        if (summary.holdings.isEmpty)
          NoticeCard(
            title: '아직 산 코인이 없습니다',
            description: '마켓에서 산 코인이 여기에 나옵니다.',
            actionLabel: '마켓으로 가기',
            onAction: () =>
                context.go('${Routes.market}?exchange=${exchange.key}'),
          )
        else
          HoldingList(
            holdings: summary.holdings,
            baseCurrency: summary.baseCurrency,
            tones: {
              for (final slice in slices)
                if (slice.tone case final tone?) slice.label: tone,
            },
            onTap: (holding) =>
                context.push(Routes.coinDetail(holding.symbol, exchange.key)),
          ),
        // 가진 것이 하나도 없으면 나눌 조각이 없어 도넛 차트를 그리지 않는다.
        if (slices.isNotEmpty) ...[
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 19, 12, 21),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 9),
                    child: Text(
                      '자산 구성',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  const SizedBox(height: 16),
                  DonutChart(
                    slices: slices,
                    baseCurrency: summary.baseCurrency,
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}
