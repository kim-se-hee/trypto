import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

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
import 'round_controller.dart';

/// 라운드와 지금 보고 있는 지갑.
typedef RoundWalletSelection = ({ActiveRound round, RoundWallet wallet});

/// 이 라운드의 지갑을 거래소마다 보여 주는 화면(포트폴리오, 입출금)이 함께 쓰는 동작.
///
/// 선택 거래소는 라우트 쿼리(`?exchange=upbit`)에 둔다. 탭 목록은 이 라운드가 가진 지갑이 정한다.
/// 보유 수량과 잔고는 탭 재활성·거래소 전환·포그라운드 복귀에서 다시 받고, 현재가는 보이는 동안
/// 실시간 시세를 구독해 덮어쓴다.
mixin RoundWalletView<W extends ConsumerStatefulWidget> on ConsumerState<W> {
  late final AppLifecycleListener _lifecycle;

  ValueNotifier<Map<String, double>> _livePrices = ValueNotifier(const {});
  VoidCallback? _cancelTickers;
  RoundWallet? _wallet;
  bool _visible = false;
  bool _primed = false;

  /// 보유 코인의 심볼별 실시간 현재가. 아직 시세가 오지 않은 코인은 없다.
  ValueListenable<Map<String, double>> get livePrices => _livePrices;

  /// 지금 가지고 있는 코인의 심볼. 이 코인의 시세만 [livePrices] 에 담는다.
  Set<String> heldSymbols(RoundWallet wallet);

  /// 잔고를 다시 받는다. 프레임 밖에서 불리므로 provider 를 무효화해도 된다.
  void refetch(RoundWallet wallet);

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

  /// `build` 에서 부른다. 라운드가 없으면 null 이고, 라운드가 바뀌면 시세 구독도 따라 옮긴다.
  RoundWalletSelection? watchSelection() {
    final activeRound = roundControllerProvider.select(
      (state) => state.activeRound,
    );
    ref.listen(
      activeRound,
      (_, round) => setState(() => _sync(_selectedWallet(round), _visible)),
    );
    final round = ref.watch(activeRound);
    final wallet = _selectedWallet(round);
    return round == null || wallet == null
        ? null
        : (round: round, wallet: wallet);
  }

  /// 셸이 이 화면을 살려 두므로, 탭 재활성·거래소 전환에서 다시 받지 않으면 매수 체결 이전
  /// 스냅샷이 그대로 남는다.
  void _sync(RoundWallet? wallet, bool visible) {
    if (_wallet?.walletId == wallet?.walletId && _visible == visible) return;
    // 첫 진입은 provider 가 알아서 조회한다. 그 뒤의 전환만 다시 받는다.
    final needsRefetch = _primed && visible;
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
          (body) => _onTickers(wallet, body),
        );
    if (needsRefetch) _refetchAfterFrame(wallet);
  }

  /// 거래소의 모든 코인 시세가 한 길로 온다. 보유 코인 것만 골라 나머지로는 다시 그리지 않는다.
  void _onTickers(RoundWallet wallet, String body) {
    final held = heldSymbols(wallet);
    if (held.isEmpty) return;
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
    _refetchAfterFrame(wallet);
  }

  void _refetchAfterFrame(RoundWallet wallet) {
    // provider 무효화는 프레임 밖에서 한다.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) refetch(wallet);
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
}

/// [RoundWalletView] 화면의 틀. 위에 거래소 탭을 두고, 라운드가 없으면 시작하라고 안내한다.
class RoundWalletScaffold extends StatelessWidget {
  const RoundWalletScaffold({
    super.key,
    required this.title,
    required this.route,
    required this.noRoundDescription,
    required this.selection,
    required this.builder,
  });

  final String title;

  /// 거래소를 옮길 때 쿼리를 붙일 이 화면의 주소.
  final String route;
  final String noRoundDescription;
  final RoundWalletSelection? selection;
  final Widget Function(RoundWalletSelection selection) builder;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: const [ThemeToggle(), MypageButton()],
      ),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(14, 4, 14, 0),
        child: switch (selection) {
          null => ListView(
            children: [
              NoticeCard(
                title: '진행 중인 라운드가 없습니다',
                description: noRoundDescription,
                actionLabel: '새 라운드 시작',
                onAction: () => context.go(Routes.roundNew),
              ),
            ],
          ),
          final selection => Column(
            children: [
              ExchangeSegment<int>(
                tone: SegmentTone.brand,
                height: 54,
                fontSize: 16,
                track: context.tryptoColors.card,
                items: [
                  for (final wallet in selection.round.wallets)
                    if (ExchangeIds.byId(wallet.exchangeId)
                        case final exchange?)
                      SegmentItem(exchange.id, exchange.name),
                ],
                value: selection.wallet.exchangeId,
                onChanged: (id) =>
                    context.go('$route?exchange=${ExchangeIds.byId(id)?.key}'),
              ),
              Expanded(child: builder(selection)),
            ],
          ),
        },
      ),
    );
  }
}
