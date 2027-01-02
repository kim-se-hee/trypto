import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trypto/features/wallet/wallet_assets.dart';
import 'package:trypto/features/wallet/withdrawal.dart';
import 'package:trypto/models/enums.dart';
import 'package:trypto/models/exchange_coin.dart';
import 'package:trypto/models/round.dart';
import 'package:trypto/models/wallet.dart';

ExchangeCoin _coin(int coinId, String symbol, String name, double price) =>
    ExchangeCoin(
      exchangeCoinId: coinId * 10,
      coinId: coinId,
      coinSymbol: symbol,
      coinName: name,
      price: price,
      changeRate: 0,
      volume: 0,
    );

final _coins = [
  _coin(1, 'BTC', '비트코인', 50000000),
  _coin(2, 'ETH', '이더리움', 3000000),
  _coin(3, 'XRP', '리플', 700),
  _coin(4, 'DOGE', '도지코인', 200),
];

WalletSnapshot _snapshot(
  List<CoinBalance> balances, {
  double available = 0,
  double locked = 0,
}) => WalletSnapshot.of(
  WalletBalances(
    exchangeId: 1,
    baseCurrencySymbol: 'KRW',
    baseCurrencyAvailable: available,
    baseCurrencyLocked: locked,
    balances: balances,
  ),
  _coins,
);

List<String> _symbols(Iterable<WalletAsset> assets) => [
  for (final asset in assets) asset.symbol,
];

void main() {
  group('WalletSnapshot', () {
    test('총 자산은 잠긴 것까지 모두 더한다', () {
      final snapshot = _snapshot(
        const [
          CoinBalance(coinId: 1, available: 0.5, locked: 0),
          CoinBalance(coinId: 3, available: 100, locked: 50),
        ],
        available: 1000000,
        locked: 200000,
      );

      expect(snapshot.cash, 1200000);
      expect(snapshot.totalValue, 1200000 + 25000000 + 105000);
    });

    test('가지고 있지 않은 상장 코인도 수량 0 으로 넣고 기준 통화는 넣지 않는다', () {
      final snapshot = _snapshot(const [
        CoinBalance(coinId: 2, available: 1, locked: 0),
      ], available: 5000);

      expect(_symbols(snapshot.assets), ['BTC', 'ETH', 'XRP', 'DOGE']);
      expect(snapshot.heldSymbols, {'ETH'});
    });

    test('사용 가능과 잠금을 더할 때 소수 오차가 생기지 않는다', () {
      final snapshot = _snapshot(const [
        CoinBalance(coinId: 1, available: 0.7, locked: 0.1),
      ]);

      expect(snapshot.assetOf(1)!.quantity, 0.8);
    });

    test('실시간 시세가 온 코인만 현재가를 바꾼다', () {
      final snapshot = _snapshot(const [
        CoinBalance(coinId: 1, available: 1, locked: 0),
        CoinBalance(coinId: 3, available: 10, locked: 0),
      ]).withPrices({'XRP': 1000});

      expect(snapshot.totalValue, 50000000 + 10000);
    });

    test('출금하면 사용 가능 수량만 줄어든다', () {
      final snapshot = _snapshot(const [
        CoinBalance(coinId: 1, available: 0.3, locked: 0.1),
      ]).withdraw(1, Decimal.parse('0.1'));

      expect(snapshot.assetOf(1)!.available, 0.2);
      expect(snapshot.assetOf(1)!.locked, 0.1);
      expect(snapshot.assetOf(1)!.quantity, 0.3);
    });
  });

  group('visibleAssets', () {
    final snapshot = _snapshot(const [
      CoinBalance(coinId: 1, available: 0.001, locked: 0), // 50,000
      CoinBalance(coinId: 3, available: 1, locked: 0), // 700
      CoinBalance(coinId: 4, available: 0, locked: 1000), // 200,000
    ]);

    test('평가금액이 큰 것부터 놓고 가지고 있지 않은 코인은 뒤에 둔다', () {
      expect(_symbols(visibleAssets(snapshot)), ['DOGE', 'BTC', 'XRP', 'ETH']);
    });

    test('심볼, 이름, 초성으로 찾는다', () {
      expect(_symbols(visibleAssets(snapshot, query: 'btc')), ['BTC']);
      expect(_symbols(visibleAssets(snapshot, query: '리플')), ['XRP']);
      expect(_symbols(visibleAssets(snapshot, query: 'ㅇㄷ')), ['ETH']);
    });

    test('소액 제외를 켜면 1,000원이 안 되는 코인과 없는 코인을 숨긴다', () {
      expect(_symbols(visibleAssets(snapshot, excludesSmall: true)), [
        'DOGE',
        'BTC',
      ]);
    });
  });

  group('출금 수량', () {
    test('쉼표를 받아 주고 소수 8자리 아래는 버린다', () {
      expect(parseWithdrawAmount('1,234.5'), Decimal.parse('1234.5'));
      expect(parseWithdrawAmount('0.123456789'), Decimal.parse('0.12345678'));
      for (final text in ['', '.', 'abc', '1.2.3', '-1']) {
        expect(parseWithdrawAmount(text), Decimal.zero, reason: text);
      }
    });

    test('0 이거나 출금 가능 수량보다 많으면 막는다', () {
      String? check(String amount, double available) =>
          validateWithdrawAmount(Decimal.parse(amount), available);

      expect(check('0', 10), '수량을 입력해 주세요.');
      expect(check('10.00000001', 10), '출금 가능 수량보다 많습니다.');
      expect(check('10', 10), isNull);
      // double 로 비교하면 0.1 + 0.2 = 0.30000000000000004 라 반대 경우에 막힌다.
      expect(check('0.3', 0.1 + 0.2), isNull);
    });
  });

  group('withdrawDestinations', () {
    final round = ActiveRound(
      roundId: 1,
      userId: 1,
      roundNumber: 1,
      status: RoundStatus.active,
      initialSeed: 0,
      emergencyFundingLimit: 0,
      emergencyChargeCount: 0,
      startedAt: DateTime(2026),
      endedAt: null,
      rules: const [],
      wallets: const [
        RoundWallet(walletId: 100, exchangeId: 1),
        RoundWallet(walletId: 101, exchangeId: 2),
        RoundWallet(walletId: 102, exchangeId: 3),
      ],
    );

    test('내 지갑은 빼고, 상장되지 않은 곳은 표시해 남긴다', () {
      final destinations = withdrawDestinations(
        round: round,
        fromWalletId: 100,
        coinId: 7,
        listedCoinIds: {
          2: {1, 2},
          3: {1, 7},
        },
      );

      expect(
        [for (final it in destinations) (it.walletId, it.name, it.isListed)],
        [(101, '빗썸', false), (102, '바이낸스', true)],
      );
    });

    test('상장 목록을 아직 모르면 막지 않는다', () {
      final destinations = withdrawDestinations(
        round: round,
        fromWalletId: 100,
        coinId: 7,
        listedCoinIds: const {},
      );

      expect(destinations.every((it) => it.isListed), isTrue);
    });
  });
}
