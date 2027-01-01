import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/api_exception.dart';
import '../../core/constants/exchanges.dart';
import '../../core/realtime/stomp_service.dart';
import '../../core/realtime/ticker_store.dart';
import '../../core/router/guard.dart';
import '../../core/theme/trypto_colors.dart';
import '../../core/widgets/exchange_segment.dart';
import '../../core/widgets/mypage_button.dart';
import '../../core/widgets/notice_card.dart';
import '../../core/widgets/theme_toggle.dart';
import '../../models/round.dart';
import '../round/round_controller.dart';
import 'asset_summary_card.dart';
import 'donut.dart';
import 'donut_chart.dart';
import 'holding_list.dart';
import 'portfolio_repository.dart';
import 'portfolio_summary.dart';

/// 선택 거래소는 라우트 쿼리(`/portfolio?exchange=upbit`)에 둔다 — 마켓과 같은 규칙이다.
/// 탭 목록은 이 라운드가 가진 지갑이 정한다.
///
/// 보유 수량과 잔고는 탭 재활성·거래소 전환·포그라운드 복귀·당김 새로고침에서 다시 받고,
/// 현재가는 보이는 동안 실시간 시세를 구독해 덮어쓴다.
class PortfolioPage extends ConsumerStatefulWidget {
  const PortfolioPage({super.key});

  @override
  ConsumerState<PortfolioPage> createState() => _PortfolioPageState();
}

class _PortfolioPageState extends ConsumerState<PortfolioPage> {
  late final AppLifecycleListener _lifecycle;

  /// 보유 코인의 심볼별 실시간 현재가. 아직 시세가 오지 않은 코인은 없다.
  ValueNotifier<Map<String, double>> _livePrices = ValueNotifier(const {});
  VoidCallback? _cancelTickers;
  RoundWallet? _wallet;
  bool _visible = false;
  bool _primed = false;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _onResume);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // go_router 의 `indexedStack` 셸은 선택되지 않은 브랜치를 `TickerMode(enabled: false)` 로
    // 감싼다. 탭이 숨어 있는 동안 체결된 주문은 이 화면 캐시에 들어오지 않는다.
    _sync(
      _selectedWallet(ref.read(roundControllerProvider).activeRound),
      TickerMode.valuesOf(context).enabled,
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _cancelTickers?.call();
    _livePrices.dispose();
    super.dispose();
  }

  /// `portfolioProvider` 는 autoDispose 가 아니고 셸이 이 화면을 살려 둔다. 탭 재활성·거래소
  /// 전환에서 무효화하지 않으면 매수 체결 이전 스냅샷이 그대로 남는다.
  void _sync(RoundWallet? wallet, bool visible) {
    if (_wallet?.walletId == wallet?.walletId && _visible == visible) return;
    // 첫 진입은 provider 가 알아서 조회한다. 그 뒤의 전환만 다시 받는다.
    final refetch = _primed && visible;
    _wallet = wallet;
    _visible = visible;
    _primed = _primed || wallet != null;

    _cancelTickers?.call();
    _cancelTickers = null;
    // 다른 거래소의 같은 코인 시세나 구독을 쉬기 전의 시세가 새 지갑에 섞이지 않게 비운다.
    _livePrices = ValueNotifier(const {});
    if (wallet == null || !visible) return;

    _cancelTickers = ref
        .read(stompServiceProvider)
        .subscribe(
          '/topic/tickers.${wallet.exchangeId}',
          (body) => _onTickers(wallet.walletId, body),
        );
    if (refetch) _refetch(wallet.walletId);
  }

  /// 거래소의 모든 코인 시세가 한 길로 온다. 보유 코인 것만 골라 나머지로는 다시 그리지 않는다.
  void _onTickers(int walletId, String body) {
    final holdings = ref
        .read(portfolioProvider(walletId))
        .valueOrNull
        ?.holdings;
    if (holdings == null) return;
    final held = {for (final holding in holdings) holding.coinSymbol};
    final changed = {
      for (final tick in decodeTickers(body))
        if (held.contains(tick.symbol)) tick.symbol: tick.price,
    };
    if (changed.isEmpty) return;
    _livePrices.value = {..._livePrices.value, ...changed};
  }

  /// 포그라운드 복귀 — 백그라운드 동안 체결된 지정가 주문을 들인다(계획서 §4.2.2).
  void _onResume() {
    final wallet = _wallet;
    if (!_visible || wallet == null) return;
    // 소켓이 끊겨 있던 동안의 옛 시세가 새로 받을 현재가를 덮지 않게 비운다.
    _livePrices.value = const {};
    _refetch(wallet.walletId);
  }

  void _refetch(int walletId) {
    // provider 무효화는 프레임 밖에서 한다.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.invalidate(portfolioProvider(walletId));
    });
  }

  /// 쿼리에 실린 거래소의 지갑. 쿼리가 없거나 그 거래소 지갑이 없으면 첫 지갑이다.
  RoundWallet? _selectedWallet(ActiveRound? round) {
    final exchange = ExchangeIds.byKey(
      GoRouterState.of(context).uri.queryParameters['exchange'],
    );
    final wallets = round?.wallets ?? const [];
    return wallets
            .where((wallet) => wallet.exchangeId == exchange.id)
            .firstOrNull ??
        wallets.firstOrNull;
  }

  @override
  Widget build(BuildContext context) {
    final activeRound = roundControllerProvider.select(
      (state) => state.activeRound,
    );
    ref.listen(
      activeRound,
      (_, round) => setState(() => _sync(_selectedWallet(round), _visible)),
    );
    final round = ref.watch(activeRound);
    final wallet = _selectedWallet(round);

    return Scaffold(
      appBar: AppBar(
        title: const Text('포트폴리오'),
        actions: const [ThemeToggle(), MypageButton()],
      ),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(14, 4, 14, 0),
        child: round == null || wallet == null
            ? ListView(
                children: [
                  NoticeCard(
                    title: '진행 중인 라운드가 없습니다',
                    description: '라운드를 시작하면 산 코인이 여기에 나옵니다.',
                    actionLabel: '새 라운드 시작',
                    onAction: () => context.go(Routes.roundNew),
                  ),
                ],
              )
            : Column(
                children: [
                  ExchangeSegment<int>(
                    tone: SegmentTone.brand,
                    height: 54,
                    fontSize: 16,
                    track: context.tryptoColors.card,
                    items: [
                      for (final wallet in round.wallets)
                        if (ExchangeIds.byId(wallet.exchangeId)
                            case final exchange?)
                          SegmentItem(exchange.id, exchange.name),
                    ],
                    value: wallet.exchangeId,
                    onChanged: (id) => context.go(
                      '${Routes.portfolio}?exchange=${ExchangeIds.byId(id)?.key}',
                    ),
                  ),
                  Expanded(child: _body(wallet)),
                ],
              ),
      ),
    );
  }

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
              valueListenable: _livePrices,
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
