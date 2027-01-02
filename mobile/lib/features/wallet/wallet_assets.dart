import 'package:decimal/decimal.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format/formatters.dart';
import '../../core/format/hangul.dart';
import '../../core/json/decimal_x.dart';
import '../../models/exchange_coin.dart';
import '../../models/wallet.dart';
import '../market/exchange_coin_repository.dart';
import '../market/market_controller.dart';
import '../round/round_controller.dart';
import 'wallet_repository.dart';

/// 지갑의 코인 한 종류. 잔고 응답에는 심볼도 이름도 현재가도 없어 거래소 코인 목록과
/// `coinId` 로 합친다. 가지고 있지 않은 상장 코인도 수량 0 으로 들어간다.
class WalletAsset {
  const WalletAsset({
    required this.coinId,
    required this.symbol,
    required this.name,
    required this.index,
    required this.available,
    required this.locked,
    required this.currentPrice,
  });

  final int coinId;
  final String symbol;
  final String name;
  final HangulIndex index;
  final double available;

  /// 아직 체결되지 않은 주문에 묶인 수량.
  final double locked;
  final double currentPrice;

  /// 사용 가능과 잠금을 더한 보유수량. double 로 더하면 0.7 + 0.1 이 0.7999… 로 나온다.
  double get quantity =>
      locked == 0 ? available : (available.dec + locked.dec).toDouble();

  double get value => quantity * currentPrice;

  bool get isHeld => available > 0 || locked > 0;

  WalletAsset copyWith({double? available, double? currentPrice}) =>
      WalletAsset(
        coinId: coinId,
        symbol: symbol,
        name: name,
        index: index,
        available: available ?? this.available,
        locked: locked,
        currentPrice: currentPrice ?? this.currentPrice,
      );
}

class WalletSnapshot {
  const WalletSnapshot({
    required this.baseCurrency,
    required this.cashAvailable,
    required this.cashLocked,
    required this.assets,
  });

  factory WalletSnapshot.of(WalletBalances balances, List<ExchangeCoin> coins) {
    final byCoinId = {
      for (final balance in balances.balances) balance.coinId: balance,
    };
    return WalletSnapshot(
      baseCurrency: balances.baseCurrencySymbol,
      cashAvailable: balances.baseCurrencyAvailable,
      cashLocked: balances.baseCurrencyLocked,
      assets: [
        for (final coin in coins)
          WalletAsset(
            coinId: coin.coinId,
            symbol: coin.coinSymbol,
            name: coin.coinName,
            index: HangulIndex(coin.coinName),
            available: byCoinId[coin.coinId]?.available ?? 0,
            locked: byCoinId[coin.coinId]?.locked ?? 0,
            currentPrice: coin.price,
          ),
      ],
    );
  }

  final String baseCurrency;

  /// 기준 통화(KRW, USDT) 잔고. 코인이 아니라 [assets] 에는 없다.
  final double cashAvailable;
  final double cashLocked;

  /// 거래소에 상장된 모든 코인.
  final List<WalletAsset> assets;

  double get cash => cashAvailable + cashLocked;

  /// 기준 통화 잔고와 모든 코인의 평가금액을 더한 값.
  double get totalValue => assets.fold(cash, (sum, asset) => sum + asset.value);

  Set<String> get heldSymbols => {
    for (final asset in assets)
      if (asset.isHeld) asset.symbol,
  };

  WalletAsset? assetOf(int coinId) =>
      assets.where((asset) => asset.coinId == coinId).firstOrNull;

  /// 현재가를 실시간 시세로 바꾼다. 시세가 오지 않은 코인은 받은 시점의 값을 그대로 쓴다.
  WalletSnapshot withPrices(Map<String, double> prices) => prices.isEmpty
      ? this
      : _withAssets(
          (asset) => switch (prices[asset.symbol]) {
            null => asset,
            final price => asset.copyWith(currentPrice: price),
          },
        );

  /// 출금한 만큼 사용 가능 수량을 줄인다.
  WalletSnapshot withdraw(int coinId, Decimal amount) => _withAssets(
    (asset) => asset.coinId == coinId
        ? asset.copyWith(available: (asset.available.dec - amount).toDouble())
        : asset,
  );

  WalletSnapshot _withAssets(WalletAsset Function(WalletAsset) change) =>
      WalletSnapshot(
        baseCurrency: baseCurrency,
        cashAvailable: cashAvailable,
        cashLocked: cashLocked,
        assets: [for (final asset in assets) change(asset)],
      );
}

/// 평가금액이 큰 것부터 늘어놓는다. 가지고 있지 않은 코인은 받은 순서대로 뒤에 둔다.
/// 검색은 심볼과 이름으로 하고, 소액 제외를 켜면 가지고 있지 않은 코인도 숨는다.
List<WalletAsset> visibleAssets(
  WalletSnapshot snapshot, {
  String query = '',
  bool excludesSmall = false,
}) {
  final search = HangulQuery(query);
  final threshold = smallAmountThreshold(snapshot.baseCurrency);
  final shown = snapshot.assets.where(
    (asset) =>
        search.matches(asset.symbol, asset.index) &&
        (!excludesSmall || asset.value >= threshold),
  );

  return [
    ...shown.where((asset) => asset.isHeld).toList()
      ..sort((a, b) => b.value.compareTo(a.value)),
    ...shown.where((asset) => !asset.isHeld),
  ];
}

typedef WalletKey = ({int exchangeId, int walletId});

/// 잔고와 거래소 코인 목록. 현재가가 낡지 않게 마켓이 받아 둔 목록을 쓰지 않고 새로 받는다.
class WalletSnapshotController
    extends FamilyAsyncNotifier<WalletSnapshot, WalletKey> {
  @override
  Future<WalletSnapshot> build(WalletKey arg) async {
    final (balances, coins) = await (
      ref.watch(walletRepositoryProvider).getBalances(arg.walletId),
      ref.watch(exchangeCoinRepositoryProvider).getCoins(arg.exchangeId),
    ).wait;
    return WalletSnapshot.of(balances, coins);
  }

  /// 출금에 성공하면 다시 받지 않고 그만큼 뺀다.
  void withdraw(int coinId, Decimal amount) {
    if (state.valueOrNull case final snapshot?) {
      state = AsyncData(snapshot.withdraw(coinId, amount));
    }
  }
}

final walletSnapshotProvider =
    AsyncNotifierProvider.family<
      WalletSnapshotController,
      WalletSnapshot,
      WalletKey
    >(WalletSnapshotController.new);

/// 라운드 지갑이 걸쳐 있는 거래소들의 상장 코인 집합(거래소 → coinId). 도착 거래소가 취급하지
/// 않는 코인은 서버가 `COIN_NOT_LISTED_ON_EXCHANGE` 로 막으므로 후보 단계에서 걸러낸다
/// (웹 RoundProvider `isCoinListed`).
///
/// 아직 목록이 오지 않은 거래소는 키가 없다. 카탈로그는 `marketCoinsProvider` 가 거래소별로
/// 캐시하고 있어 지갑 화면이 다시 내려받지 않는다.
final listedCoinIdsProvider = Provider<Map<int, Set<int>>>((ref) {
  final round = ref.watch(
    roundControllerProvider.select((state) => state.activeRound),
  );
  if (round == null) return const <int, Set<int>>{};

  return <int, Set<int>>{
    for (final wallet in round.wallets)
      if (ref.watch(marketCoinsProvider(wallet.exchangeId)).valueOrNull
          case final coins?)
        wallet.exchangeId: <int>{for (final entry in coins) entry.coin.coinId},
  };
});
