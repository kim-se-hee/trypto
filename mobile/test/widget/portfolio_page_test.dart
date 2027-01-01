import 'dart:convert';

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

import '../support/fake_stomp.dart';

/// 잔고와 보유 코인은 탭에 들어올 때마다 다시 받고, 현재가는 보이는 동안 실시간 시세를 따른다.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SessionStore store;
  late SessionExpiryNotifier expiry;
  late Dio dio;
  late DioAdapter adapter;
  late FakeStompService stomp;
  late ProviderContainer container;

  Map<String, dynamic> envelope(Object? data) => {
    'status': 200,
    'code': 'SUCCESS',
    'message': '',
    'data': data,
  };

  void onGet(String path, Object? data) =>
      adapter.onGet(path, (server) => server.reply(200, envelope(data)));

  Map<String, dynamic> holding(
    int id,
    String symbol,
    String name,
    double quantity,
    double avg,
    double price,
  ) => {
    'coinId': id,
    'coinSymbol': symbol,
    'coinName': name,
    'quantity': quantity,
    'avgBuyPrice': avg,
    'currentPrice': price,
  };

  void stubPortfolio(
    int walletId, {
    required double cash,
    String base = 'KRW',
    List<Map<String, dynamic>> holdings = const [],
  }) => onGet('/api/wallets/$walletId/portfolio', {
    'exchangeId': walletId - 99,
    'baseCurrencyBalance': cash,
    'baseCurrencySymbol': base,
    'holdings': holdings,
  });

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    store = SessionStore();
    expiry = SessionExpiryNotifier();
    stomp = FakeStompService();
    dio = buildDio(store: store, expiry: expiry, baseUrl: 'http://test.local');
    adapter = DioAdapter(dio: dio);

    onGet('/api/users/me', {
      'userId': 1,
      'nickname': '테스터',
      'createdAt': '2026-07-01T09:00:00',
    });
    onGet('/api/rounds/active', {
      'roundId': 10,
      'userId': 1,
      'roundNumber': 1,
      'status': 'ACTIVE',
      'initialSeed': 10000000.0,
      'emergencyFundingLimit': 0.0,
      'emergencyChargeCount': 0,
      'startedAt': '2026-07-01T09:00:00',
      'endedAt': null,
      'rules': <Object>[],
      'wallets': [
        {'walletId': 100, 'exchangeId': 1},
        {'walletId': 102, 'exchangeId': 3},
      ],
    });
    onGet('/api/rounds/summary', {'totalRoundCount': 1});
    for (final exchangeId in [1, 3]) {
      onGet('/api/exchanges/$exchangeId/coins', [
        {
          'exchangeCoinId': 1,
          'coinId': 1,
          'coinSymbol': 'BTC',
          'coinName': '비트코인',
          'price': exchangeId == 1 ? 2000.0 : 20.0,
          'changeRate': 0.0,
          'volume': 1.0,
        },
      ]);
    }
    stubPortfolio(
      100,
      cash: 1000,
      holdings: [
        holding(1, 'BTC', '비트코인', 1, 1000, 2000),
        holding(2, 'ETH', '이더리움', 2, 1000, 500),
      ],
    );
    stubPortfolio(
      102,
      cash: 50,
      base: 'USDT',
      holdings: [holding(1, 'BTC', '비트코인', 1, 10, 20)],
    );
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> open(WidgetTester tester, [String path = '/portfolio']) async {
    tester.view
      ..physicalSize = const Size(390, 1600)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await store.save('session-id');
    container = ProviderContainer(
      overrides: [
        sessionStoreProvider.overrideWithValue(store),
        sessionExpiryProvider.overrideWithValue(expiry),
        dioProvider.overrideWithValue(dio),
        stompServiceProvider.overrideWithValue(stomp),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const TryptoApp()),
    );
    await settle(tester);
    container.read(routerProvider).go(path);
    await settle(tester);
  }

  Future<void> tick(
    WidgetTester tester,
    int exchangeId,
    String symbol,
    double price,
  ) async {
    stomp.emit(
      '/topic/tickers.$exchangeId',
      jsonEncode([
        {
          'coinId': 1,
          'symbol': symbol,
          'price': price,
          'changeRate': 0,
          'quoteTurnover': 0,
          'timestamp': 1,
        },
      ]),
    );
    await tester.pump();
  }

  /// 큰 금액. 원 단위는 작은 글자로 이어 붙인다.
  Finder total(String text) => find.text(text, findRichText: true);

  double top(WidgetTester tester, String text) =>
      tester.getTopLeft(find.text(text)).dy;

  testWidgets('합계를 계산하고 평가금액이 큰 코인부터 놓는다', (tester) async {
    await open(tester);

    expect(total('4,000 원'), findsOneWidget); // 1,000 + 2,000 + 2×500
    expect(find.text('3,000원'), findsNWidgets(2)); // 총평가와 총매수
    expect(find.text('0원'), findsOneWidget); // 평가손익
    expect(top(tester, '비트코인'), lessThan(top(tester, '이더리움')));
    expect(tester.takeException(), isNull);
  });

  testWidgets('실시간 시세가 오면 금액과 순서가 따라 바뀐다', (tester) async {
    await open(tester);

    await tick(tester, 1, 'ETH', 3000);

    expect(total('9,000 원'), findsOneWidget);
    expect(find.text('+5,000원'), findsOneWidget);
    expect(top(tester, '이더리움'), lessThan(top(tester, '비트코인')));

    // 갖고 있지 않은 코인의 시세는 상관없다.
    await tick(tester, 1, 'DOGE', 9999);
    expect(total('9,000 원'), findsOneWidget);
  });

  testWidgets('거래소를 옮기면 그 거래소 시세만 받고 이전 거래소 시세가 섞이지 않는다', (tester) async {
    await open(tester);
    await tick(tester, 1, 'BTC', 7777);

    await tester.tap(find.text('바이낸스'));
    await settle(tester);

    expect(total(r'$70.00'), findsNWidgets(2)); // 요약과 도넛 가운데
    expect(stomp.destinations, ['/topic/tickers.3']);

    await tick(tester, 3, 'BTC', 30);
    expect(total(r'$80.00'), findsNWidgets(2));
  });

  testWidgets('다른 탭에 다녀오면 잔고를 다시 받고, 나가 있는 동안은 시세를 받지 않는다', (tester) async {
    await open(tester);

    container.read(routerProvider).go('/ranking');
    await settle(tester);
    expect(stomp.destinations, isEmpty);

    stubPortfolio(100, cash: 5000);
    container.read(routerProvider).go('/portfolio');
    await settle(tester);

    expect(total('5,000 원'), findsOneWidget);
    expect(find.text('아직 산 코인이 없습니다'), findsOneWidget);
  });

  testWidgets('수익률을 누르면 수익률로 줄을 세우고 한 번 더 누르면 뒤집는다', (tester) async {
    stubPortfolio(
      100,
      cash: 0,
      holdings: [
        holding(1, 'BTC', '비트코인', 1, 1000, 1100),
        holding(2, 'ETH', '이더리움', 1, 100, 300),
      ],
    );
    await open(tester);
    expect(top(tester, '비트코인'), lessThan(top(tester, '이더리움')));

    await tester.tap(find.text('수익률'));
    await tester.pump();
    expect(top(tester, '이더리움'), lessThan(top(tester, '비트코인')));

    await tester.tap(find.text('수익률'));
    await tester.pump();
    expect(top(tester, '비트코인'), lessThan(top(tester, '이더리움')));
  });

  testWidgets('범례를 누르면 가운데에 그 조각이 나오고 다시 누르면 돌아온다', (tester) async {
    await open(tester);
    expect(find.text('총 자산'), findsOneWidget);

    await tester.tap(find.text('KRW'));
    await tester.pumpAndSettle();
    expect(find.text('총 자산'), findsNothing);
    expect(find.text('보유 KRW'), findsNWidgets(2)); // 요약과 도넛 가운데

    await tester.tap(find.text('KRW'));
    await tester.pumpAndSettle();
    expect(find.text('총 자산'), findsOneWidget);
  });

  testWidgets('못 불러오면 안내를 띄우고 다시 시도할 수 있다', (tester) async {
    adapter.onGet(
      '/api/wallets/100/portfolio',
      (server) => server.reply(500, {
        'status': 500,
        'code': 'INTERNAL_SERVER_ERROR',
        'message': '',
        'data': null,
      }),
    );
    await open(tester);
    expect(find.text('포트폴리오를 불러오지 못했습니다'), findsOneWidget);

    stubPortfolio(100, cash: 777);
    await tester.tap(find.text('다시 시도'));
    await settle(tester);
    expect(total('777 원'), findsOneWidget);
  });

  testWidgets('라운드가 없으면 새 라운드를 시작하라고 안내한다', (tester) async {
    adapter.onGet(
      '/api/rounds/active',
      (server) => server.reply(404, {
        'status': 404,
        'code': 'ROUND_NOT_ACTIVE',
        'message': '',
        'data': null,
      }),
    );
    await open(tester);

    expect(find.text('진행 중인 라운드가 없습니다'), findsOneWidget);
    expect(find.text('업비트'), findsNothing);
    expect(stomp.destinations, isEmpty);
  });

  testWidgets('코인을 누르면 그 거래소의 가격으로 상세가 열리고 실시간으로 바뀐다', (tester) async {
    // 마켓은 업비트를 보던 채로 두고 포트폴리오는 바이낸스를 연다.
    await open(tester, '/portfolio?exchange=binance');

    await tester.tap(find.text('비트코인'));
    await settle(tester);
    expect(find.text('20.00'), findsOneWidget);

    await tick(tester, 3, 'BTC', 33);
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('33.00'), findsOneWidget);
  });

  testWidgets('좁은 폰에서 금액이 커도 넘치지 않는다', (tester) async {
    stubPortfolio(
      100,
      cash: 12345678901,
      holdings: [
        holding(1, 'BTC', '비트코인', 123.4567, 62150000, 165273000),
        holding(2, 'HOLO', '홀로월드에이아이', 12345678.9, 40.5, 48.5),
      ],
    );
    await open(tester);
    tester.view.physicalSize = const Size(320, 1600);
    await settle(tester);

    expect(tester.takeException(), isNull);
  });
}
