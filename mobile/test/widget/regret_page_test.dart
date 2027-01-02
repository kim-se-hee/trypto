import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';
import 'package:trypto/app.dart';
import 'package:trypto/core/api/api_client.dart';
import 'package:trypto/core/auth/session_store.dart';
import 'package:trypto/core/realtime/stomp_service.dart';
import 'package:trypto/core/router/router.dart';
import 'package:trypto/core/widgets/edge_switch.dart';
import 'package:trypto/features/regret/me_vs_me_card.dart';
import 'package:trypto/features/regret/regret_chart.dart';

import '../support/fake_stomp.dart';

/// 어긴 거래 하나. 손실은 거래소 통화로 적는다.
typedef _Trade = ({
  String day,
  String coin,
  int exchangeId,
  Map<String, double> losses,
});

/// 서버는 거래소 이름을 영문으로 준다.
const _exchangeNames = {1: 'UPBIT', 2: 'BITHUMB', 3: 'BINANCE'};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SessionStore store;
  late SessionExpiryNotifier expiry;
  late Dio dio;
  late DioAdapter adapter;
  late ProviderContainer container;

  void reply(String path, int status, String code, Object? data) =>
      adapter.onGet(
        path,
        (server) => server.reply(status, {
          'status': status,
          'code': code,
          'message': '',
          'data': data,
        }),
      );

  void onGet(String path, Object? data) => reply(path, 200, 'SUCCESS', data);

  double krw(double amount, int exchangeId) =>
      exchangeId == 3 ? amount * 1400 : amount;

  Map<String, dynamic> violation(_Trade trade) {
    final total = trade.losses.values.fold(0.0, (sum, loss) => sum + loss);
    return {
      'violationDetailId': trade.day.hashCode,
      'orderId': 1,
      'exchangeId': trade.exchangeId,
      'exchangeName': _exchangeNames[trade.exchangeId],
      'currency': trade.exchangeId == 3 ? 'USDT' : 'KRW',
      'coinSymbol': trade.coin,
      'violatedRules': [
        for (final MapEntry(key: rule, value: loss) in trade.losses.entries)
          {
            'ruleType': rule,
            'lossAmount': loss,
            'lossAmountKrw': krw(loss, trade.exchangeId),
            'unrealizedLossAmountKrw': krw(loss, trade.exchangeId),
            'realizations': <Object>[],
          },
      ],
      'totalLossAmount': total,
      'totalLossAmountKrw': krw(total, trade.exchangeId),
      'occurredAt': '${trade.day}T10:00:00',
    };
  }

  /// 자산이 줄곧 1,000만원인 라운드. 어긴 거래만 바꿔 가며 쓴다.
  void stubRegret({
    List<_Trade> trades = const [],
    int days = 3,
    bool hasBtcPrice = true,
    Map<String, double> thresholds = const {
      'CHASE_BUY_BAN': 15,
      'AVERAGING_DOWN_LIMIT': 2,
    },
  }) {
    double lossOf(Iterable<_Trade> trades, [String? rule]) => [
      for (final trade in trades)
        for (final MapEntry(:key, :value) in trade.losses.entries)
          if (rule == null || rule == key) krw(value, trade.exchangeId),
    ].fold(0, (sum, loss) => sum + loss);
    String dayOf(int index) => '2026-12-0${index + 1}';
    Iterable<_Trade> until(int index) =>
        trades.where((trade) => trade.day.compareTo(dayOf(index)) <= 0);

    onGet('/api/rounds/7/regret', {
      'roundId': 7,
      'analysisStart': dayOf(0),
      'analysisEnd': dayOf(days - 1),
      'totalViolationLoss': lossOf(trades),
      'actualAsset': 10000000,
      'ruleFollowedAsset': 10000000 + lossOf(trades),
      'totalViolations': trades.length,
      'ruleImpacts': [
        for (final MapEntry(key: rule, value: threshold) in thresholds.entries)
          {
            'ruleType': rule,
            'thresholdValue': threshold,
            'violationCount': trades
                .where((trade) => trade.losses.containsKey(rule))
                .length,
            'totalLossAmount': lossOf(trades, rule),
          },
      ],
      'violationDetails': trades.map(violation).toList(),
    });
    onGet('/api/rounds/7/regret/chart', {
      'roundId': 7,
      'totalDays': days,
      'assetHistory': [
        for (var i = 0; i < days; i++)
          {
            'snapshotDate': dayOf(i),
            'actualAsset': 10000000,
            'ruleFollowedAsset': 10000000 + lossOf(until(i)),
            'btcHoldAsset': hasBtcPrice ? 10000000 + i * 100000 : 0,
          },
      ],
      'violationMarkers': [
        for (final trade in trades)
          {'snapshotDate': trade.day, 'assetValue': 10000000},
      ],
      'emergencyCharges': <Object>[],
    });
  }

  const losses = <_Trade>[
    (
      day: '2026-12-01',
      coin: 'BTC',
      exchangeId: 1,
      losses: {'CHASE_BUY_BAN': 30000},
    ),
    (
      day: '2026-12-02',
      coin: 'SOL',
      exchangeId: 3,
      losses: {'AVERAGING_DOWN_LIMIT': -5},
    ),
    (
      day: '2026-12-03',
      coin: 'ETH',
      exchangeId: 1,
      losses: {'CHASE_BUY_BAN': 50000, 'AVERAGING_DOWN_LIMIT': 20000},
    ),
  ];

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    store = SessionStore();
    expiry = SessionExpiryNotifier();
    dio = buildDio(store: store, expiry: expiry, baseUrl: 'http://test.local');
    adapter = DioAdapter(dio: dio);

    onGet('/api/users/me', {
      'userId': 1,
      'nickname': '테스터',
      'createdAt': '2026-07-01T09:00:00',
    });
    onGet('/api/rounds/active', {
      'roundId': 7,
      'userId': 1,
      'roundNumber': 1,
      'status': 'ACTIVE',
      'initialSeed': 10000000,
      'emergencyFundingLimit': 1000000,
      'emergencyChargeCount': 3,
      'startedAt': '2026-12-01T09:00:00',
      'endedAt': null,
      'rules': <Object>[],
      'wallets': [
        {'walletId': 11, 'exchangeId': 1},
      ],
    });
    onGet('/api/rounds/summary', {'totalRoundCount': 1});
    for (final exchangeId in [1, 2, 3]) {
      onGet('/api/exchanges/$exchangeId/coins', <Object>[]);
    }
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> open(WidgetTester tester) async {
    tester.view
      ..physicalSize = const Size(390, 2400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await store.save('session-id');
    container = ProviderContainer(
      overrides: [
        sessionStoreProvider.overrideWithValue(store),
        sessionExpiryProvider.overrideWithValue(expiry),
        dioProvider.overrideWithValue(dio),
        stompServiceProvider.overrideWithValue(FakeStompService()),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const TryptoApp()),
    );
    await settle(tester);
    container.read(routerProvider).go('/regret');
    await settle(tester);
  }

  Finder inChart(String text) => find.descendant(
    of: find.byType(RegretChartCard),
    matching: find.text(text),
  );
  Finder inMeVsMe(String text) =>
      find.descendant(of: find.byType(MeVsMeCard), matching: find.text(text));
  Finder inSheet(String text) =>
      find.descendant(of: find.byType(BottomSheet), matching: find.text(text));

  group('한마디 요약', () {
    Future<void> expectHeadline(
      WidgetTester tester,
      List<_Trade> trades,
      List<String> lines,
    ) async {
      stubRegret(trades: trades);
      await open(tester);
      for (final line in lines) {
        expect(find.text(line), findsOneWidget);
      }
    }

    testWidgets('잃었으면 더 벌었을 금액을 적는다', (tester) async {
      await expectHeadline(tester, losses, ['원칙만 지켰다면', '93,000원', '더 벌었습니다.']);
    });

    testWidgets('어긴 쪽이 이득이었으면 그렇게 적는다', (tester) async {
      await expectHeadline(
        tester,
        [losses[1]],
        ['원칙을 어긴 게 오히려', '7,000원', '이득이었습니다.'],
      );
    });

    testWidgets('어긴 거래가 없으면 금액을 적지 않는다', (tester) async {
      await expectHeadline(tester, [], ['원칙을 어긴 거래가', '없습니다.']);
      expect(find.text('0원'), findsNWidgets(2)); // 나 vs 나 의 원칙 두 개
      expect(find.text('해당 조건의 위반 거래가 없습니다.'), findsOneWidget);
    });

    testWidgets('어겼지만 잃은 돈이 0원이면 그렇게 적는다', (tester) async {
      await expectHeadline(
        tester,
        [
          losses[0],
          (
            day: '2026-12-02',
            coin: 'XRP',
            exchangeId: 1,
            losses: {'CHASE_BUY_BAN': -30000},
          ),
        ],
        ['원칙을 어겼지만', '잃은 돈은 없습니다.'],
      );
    });
  });

  group('나 vs 나', () {
    testWidgets('원칙마다 어떻게 몇 번 어겼고 얼마를 잃었는지 적는다', (tester) async {
      stubRegret(trades: losses);
      await open(tester);

      expect(inMeVsMe('하루 15% 이상 오른 코인 매수 2번'), findsOneWidget);
      expect(inMeVsMe('−80,000원'), findsOneWidget);
      expect(inMeVsMe('코인마다 2회를 넘긴 물타기 2번'), findsOneWidget);
      expect(inMeVsMe('−13,000원'), findsOneWidget);
      expect(inMeVsMe('+2.00%'), findsOneWidget);
    });

    testWidgets('끄면 그 원칙이 그래프에서 빠지고, 모두 끄면 선이 사라진다', (tester) async {
      stubRegret(trades: losses);
      await open(tester);
      expect(inChart('10,093,000원'), findsOneWidget);

      await tester.tap(inMeVsMe('추격 매수 금지'));
      await settle(tester);
      expect(inChart('10,013,000원'), findsOneWidget);

      await tester.tap(find.byType(EdgeSwitch).at(1));
      await settle(tester);
      expect(inChart('규칙 준수 시'), findsNothing);
      expect(inChart('어겨서 잃은 돈'), findsNothing);
      expect(inChart('실제'), findsOneWidget);

      await tester.tap(inMeVsMe('BTC만 홀드한 나'));
      await settle(tester);
      expect(inChart('BTC 홀드'), findsNothing);
    });

    testWidgets('정한 원칙이 없어도 BTC 는 견주어 볼 수 있다', (tester) async {
      stubRegret(thresholds: {});
      await open(tester);

      expect(inMeVsMe('설정한 투자 원칙이 없습니다.'), findsOneWidget);
      expect(inMeVsMe('BTC만 홀드한 나'), findsOneWidget);
      expect(inChart('규칙 준수 시'), findsNothing);
    });
  });

  group('그래프', () {
    testWidgets('누른 날의 금액을 아래에 적는다', (tester) async {
      stubRegret(trades: losses);
      await open(tester);
      expect(inChart('10,200,000원'), findsOneWidget);

      final plot = tester.getRect(
        find
            .descendant(
              of: find.byType(RegretChartCard),
              matching: find.byType(GestureDetector),
            )
            .first,
      );
      await tester.tapAt(plot.centerLeft + const Offset(46, 0));
      await settle(tester);
      expect(inChart('10,030,000원'), findsOneWidget);
      expect(inChart('10,000,000원'), findsNWidgets(2)); // 실제와 BTC 홀드

      await tester.dragFrom(
        plot.centerLeft + const Offset(60, 0),
        const Offset(400, 0),
      );
      await settle(tester);
      expect(inChart('10,200,000원'), findsOneWidget);
    });

    testWidgets('비트코인 시세가 없으면 BTC 홀드를 그리지 않는다', (tester) async {
      stubRegret(trades: losses, hasBtcPrice: false);
      await open(tester);

      expect(inChart('BTC 홀드'), findsNothing);
      expect(inChart('실제'), findsOneWidget);
    });

    testWidgets('기록이 하루 치뿐이면 선 대신 안내를 적는다', (tester) async {
      stubRegret(days: 1);
      await open(tester);

      expect(inChart('그래프는 이틀 치 기록이 모이면 그려집니다.'), findsOneWidget);
      expect(inMeVsMe('BTC만 홀드한 나'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('규칙 위반 거래', () {
    testWidgets('최근 것부터, 둘 이상 어겼으면 원칙마다 금액을 적는다', (tester) async {
      stubRegret(trades: losses);
      await open(tester);

      expect(find.text('업비트'), findsNWidgets(2));
      expect(find.text('바이낸스'), findsOneWidget);
      final eth = tester.getTopLeft(find.text('12/3'));
      final btc = tester.getTopLeft(find.text('12/1'));
      expect(eth.dy, lessThan(btc.dy));
      expect(find.text('−70,000원'), findsOneWidget);
      expect(find.text('추격 매수 금지 −50,000원'), findsOneWidget);
      expect(find.text('물타기 제한 −20,000원'), findsOneWidget);
      expect(find.text('+5.00 USDT'), findsOneWidget);
    });

    testWidgets('지갑과 손익으로 거른다', (tester) async {
      stubRegret(trades: losses);
      await open(tester);

      await tester.tap(find.text('손실 2'));
      await settle(tester);
      expect(find.text('+5.00 USDT'), findsNothing);

      await tester.tap(find.text('모든 지갑'));
      await settle(tester);
      await tester.tap(find.text('바이낸스').last);
      await settle(tester);
      expect(find.text('전체 1'), findsOneWidget);
      expect(find.text('해당 조건의 위반 거래가 없습니다.'), findsOneWidget);

      await tester.tap(find.text('수익 1'));
      await settle(tester);
      expect(find.text('+5.00 USDT'), findsOneWidget);
    });

    testWidgets('지갑이 하나뿐이면 고르는 칸이 없다', (tester) async {
      stubRegret(trades: [losses[0]]);
      await open(tester);
      expect(find.text('모든 지갑'), findsNothing);
    });

    testWidgets('누르면 체결 시각과 원화 금액을 보여 준다', (tester) async {
      stubRegret(trades: losses);
      await open(tester);

      await tester.tap(find.text('+5.00 USDT'));
      await settle(tester);
      expect(inSheet('원화로 바꾼 금액'), findsOneWidget);
      expect(inSheet('+7,000원'), findsOneWidget);
      expect(inSheet('12월 2일 10:00 바이낸스'), findsOneWidget);
    });
  });

  group('보여 줄 것이 없을 때', () {
    testWidgets('아직 집계하지 않았으면 언제 집계되는지 알린다', (tester) async {
      onGet('/api/rounds/7/regret', {
        'roundId': 7,
        'analysisStart': null,
        'analysisEnd': null,
        'totalViolationLoss': 0,
        'actualAsset': 0,
        'ruleFollowedAsset': 0,
        'totalViolations': 0,
        'ruleImpacts': <Object>[],
        'violationDetails': <Object>[],
      });
      onGet('/api/rounds/7/regret/chart', {
        'roundId': 7,
        'totalDays': 0,
        'assetHistory': <Object>[],
        'violationMarkers': <Object>[],
        'emergencyCharges': <Object>[],
      });
      await open(tester);

      expect(find.text('아직 복기할 기록이 없습니다'), findsOneWidget);
      expect(find.text('거래하러 가기'), findsOneWidget);
    });

    testWidgets('라운드가 없으면 시작하게 한다', (tester) async {
      reply('/api/rounds/active', 409, 'ROUND_NOT_ACTIVE', null);
      await open(tester);
      expect(find.text('새 라운드 시작'), findsOneWidget);
    });

    testWidgets('불러오지 못하면 다시 시도할 수 있다', (tester) async {
      stubRegret(trades: losses);
      reply('/api/rounds/7/regret', 500, 'INTERNAL_SERVER_ERROR', null);
      await open(tester);
      expect(find.text('투자 복기를 불러오지 못했습니다'), findsOneWidget);

      stubRegret(trades: losses);
      await tester.tap(find.text('다시 시도'));
      await settle(tester);
      expect(find.text('93,000원'), findsOneWidget);
    });
  });
}
