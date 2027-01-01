import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:trypto/app.dart';
import 'package:trypto/core/api/api_client.dart';
import 'package:trypto/core/auth/session_store.dart';
import 'package:trypto/core/realtime/stomp_service.dart';
import 'package:trypto/features/market/coin_row.dart';
import 'package:trypto/features/market/order_sheet.dart';

import '../support/fake_stomp.dart';

/// 계획서 §7-⑧ — 시장가 매수를 고르면 수량 칸이 사라지고, 전송 바디에 `volume` 이 없고
/// `price` 에 총액이 실린다. 이 규칙을 어기면 서버가 400 이다.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SessionStore store;
  late SessionExpiryNotifier expiry;
  late Dio dio;
  late DioAdapter adapter;
  late FakeStompService stomp;
  late List<RequestOptions> requests;

  Map<String, dynamic> envelope(Object? data, {String code = 'SUCCESS'}) => {
    'status': 200,
    'code': code,
    'message': '',
    'data': data,
  };

  Map<String, dynamic> coin(
    int id,
    String symbol,
    String name,
    double price, {
    double? tickSize,
  }) => {
    'exchangeCoinId': id,
    'coinId': id,
    'coinSymbol': symbol,
    'coinName': name,
    'price': price,
    'changeRate': 0.01,
    'volume': 1e11,
    'tickSize': tickSize,
  };

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    store = SessionStore();
    expiry = SessionExpiryNotifier();
    stomp = FakeStompService();
    requests = [];
    dio = buildDio(store: store, expiry: expiry, baseUrl: 'http://test.local');
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          requests.add(options);
          handler.next(options);
        },
      ),
    );
    adapter = DioAdapter(dio: dio);

    adapter
      ..onGet(
        '/api/users/me',
        (server) => server.reply(
          200,
          envelope({
            'userId': 1,
            'nickname': '테스터',
            'createdAt': '2026-07-01T09:00:00',
          }),
        ),
      )
      ..onGet(
        '/api/rounds/active',
        (server) => server.reply(
          200,
          envelope({
            'roundId': 10,
            'userId': 1,
            'roundNumber': 1,
            'status': 'ACTIVE',
            'initialSeed': 10000000.0,
            'emergencyFundingLimit': 1000000.0,
            'emergencyChargeCount': 3,
            'startedAt': '2026-07-01T09:00:00',
            'endedAt': null,
            'rules': <Object>[],
            'wallets': [
              {'walletId': 100, 'exchangeId': 1},
              {'walletId': 300, 'exchangeId': 3},
            ],
          }),
        ),
      )
      ..onGet(
        '/api/rounds/summary',
        (server) => server.reply(200, envelope({'totalRoundCount': 1})),
      )
      ..onGet(
        '/api/exchanges/1/coins',
        (server) => server.reply(
          200,
          envelope([
            coin(1, 'BTC', '비트코인', 96000000),
            coin(2, 'ETH', '이더리움', 5300000),
          ]),
        ),
      )
      ..onGet(
        '/api/candles',
        (server) => server.reply(200, envelope(<Object>[])),
        queryParameters: {
          'exchange': 'UPBIT',
          'coin': 'BTC',
          'interval': '1d',
          'limit': 180,
        },
      )
      ..onGet(
        '/api/orders/available',
        (server) => server.reply(
          200,
          envelope({'available': 10000000.0, 'currentPrice': 96000000.0}),
        ),
        queryParameters: {
          'walletId': 100,
          'exchangeCoinId': 1,
          'side': 'BUY',
        },
      )
      ..onGet(
        '/api/orders/available',
        (server) => server.reply(
          200,
          envelope({'available': 0.5, 'currentPrice': 96000000.0}),
        ),
        queryParameters: {
          'walletId': 100,
          'exchangeCoinId': 1,
          'side': 'SELL',
        },
      )
      ..onPost(
        '/api/orders',
        (server) => server.reply(
          201,
          envelope({
            'orderId': 55,
            'side': 'BUY',
            'orderType': 'MARKET',
            'quantity': 0.00052,
            'orderAmount': 50000.0,
            'fee': 25.0,
            'filledPrice': 96000000.0,
            'price': null,
            'status': 'FILLED',
            'createdAt': '2026-07-15T10:00:00',
            'filledAt': '2026-07-15T10:00:00',
          }, code: 'CREATED'),
        ),
        data: Matchers.any,
      );
  });

  void stubHistory(
    String status,
    List<Map<String, dynamic>> content, {
    int walletId = 100,
  }) {
    adapter.onGet(
      '/api/orders',
      (server) => server.reply(
        200,
        envelope({'content': content, 'nextCursor': null, 'hasNext': false}),
      ),
      queryParameters: {
        'walletId': walletId,
        'exchangeCoinId': 1,
        'status': status,
        'size': 20,
      },
    );
  }

  /// 거래소의 코인을 하나로 바꾸고, 그 코인의 주문 화면이 부르는 조회를 채운다.
  void stubOnlyCoin({
    required int exchangeId,
    required String exchangeCode,
    required int walletId,
    required String symbol,
    required double price,
    double? tickSize,
  }) {
    adapter.onGet(
      '/api/exchanges/$exchangeId/coins',
      (server) => server.reply(
        200,
        envelope([coin(1, symbol, symbol, price, tickSize: tickSize)]),
      ),
    );
    for (final side in ['BUY', 'SELL']) {
      adapter.onGet(
        '/api/orders/available',
        (server) =>
            server.reply(200, envelope({'available': 1000.0, 'currentPrice': price})),
        queryParameters: {'walletId': walletId, 'exchangeCoinId': 1, 'side': side},
      );
    }
    adapter.onGet(
      '/api/candles',
      (server) => server.reply(200, envelope(<Object>[])),
      queryParameters: {
        'exchange': exchangeCode,
        'coin': symbol,
        'interval': '1d',
        'limit': 180,
      },
    );
    stubHistory('FILLED', [], walletId: walletId);
    stubHistory('PENDING', [], walletId: walletId);
  }

  Map<String, dynamic> pendingOrder(int orderId, double price) => {
    'orderId': orderId,
    'exchangeCoinId': 1,
    'side': 'BUY',
    'orderType': 'LIMIT',
    'quantity': 0.001,
    'filledPrice': null,
    'price': price,
    'orderAmount': null,
    'fee': null,
    'createdAt': '2026-07-15T10:00:00',
    'filledAt': null,
  };

  Future<void> openDetail(WidgetTester tester, {String? exchange}) async {
    // 기본 800×600 은 가로 화면이라 시트 안의 입력 칸이 뷰포트 밖으로 밀려 빌드되지 않는다.
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await store.save('session-id');
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sessionStoreProvider.overrideWithValue(store),
          sessionExpiryProvider.overrideWithValue(expiry),
          dioProvider.overrideWithValue(dio),
          stompServiceProvider.overrideWithValue(stomp),
        ],
        child: const TryptoApp(),
      ),
    );
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pumpAndSettle();

    if (exchange != null) {
      await tester.tap(find.text(exchange));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.byType(CoinRow).first);
    await tester.pumpAndSettle();
  }

  Future<void> openSheet(WidgetTester tester, String side) async {
    // 화면 아래의 매도는 테두리 버튼, 매수는 채운 버튼이다.
    await tester.tap(
      find.widgetWithText(side == '매수' ? FilledButton : OutlinedButton, side),
    );
    await tester.pumpAndSettle();
    expect(find.byType(OrderSheet), findsOneWidget);
  }

  Finder inSheet(Finder matching) =>
      find.descendant(of: find.byType(OrderSheet), matching: matching);

  String? priceText(WidgetTester tester) => tester
      .widget<TextField>(inSheet(find.byType(TextField)).at(0))
      .controller
      ?.text;

  Future<void> press(WidgetTester tester, IconData icon) async {
    await tester.tap(inSheet(find.byIcon(icon)));
    await tester.pumpAndSettle();
  }

  Map<String, dynamic> placedOrder() => requests
      .lastWhere((request) => request.path == '/api/orders' && request.method == 'POST')
      .data as Map<String, dynamic>;

  testWidgets('시트를 열면 지정가 칸이 현재가로 채워지고 오류 문구가 뜨지 않는다', (tester) async {
    stubHistory('FILLED', []);
    stubHistory('PENDING', []);
    await openDetail(tester);
    await openSheet(tester, '매수');

    // 웹은 코인·탭이 바뀔 때마다 가격 칸을 현재가로 미리 채운다(OrderPanel.tsx:257-263).
    final fields = inSheet(find.byType(TextField));
    expect(
      tester.widget<TextField>(fields.at(0)).controller?.text,
      '96,000,000',
    );
    // 프리필된 가격을 '손댄 것' 으로 세면 열자마자 붉은 문구가 뜬다.
    expect(inSheet(find.text('수량을 입력해 주세요.')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('1원 미만 코인도 가격 버튼이 거래소 단위로 한 칸씩 움직인다', (tester) async {
    stubOnlyCoin(
      exchangeId: 1,
      exchangeCode: 'UPBIT',
      walletId: 100,
      symbol: 'BTT',
      price: 0.01,
    );
    await openDetail(tester);
    await openSheet(tester, '매수');

    expect(priceText(tester), '0.01');
    await press(tester, LucideIcons.minus);
    expect(priceText(tester), '0.00999');
    await press(tester, LucideIcons.plus);
    await press(tester, LucideIcons.plus);
    expect(priceText(tester), '0.0101');
    expect(tester.takeException(), isNull);
  });

  testWidgets('바이낸스 코인은 서버가 준 그 코인의 단위로 한 칸씩 움직인다', (tester) async {
    stubOnlyCoin(
      exchangeId: 3,
      exchangeCode: 'BINANCE',
      walletId: 300,
      symbol: 'PEPE',
      price: 0.00001234,
      tickSize: 1e-8,
    );
    await openDetail(tester, exchange: '바이낸스');
    await openSheet(tester, '매수');

    expect(priceText(tester), '0.00001234');
    await press(tester, LucideIcons.minus);
    expect(priceText(tester), '0.00001233');
    await press(tester, LucideIcons.plus);
    await press(tester, LucideIcons.plus);
    expect(priceText(tester), '0.00001235');
    expect(tester.takeException(), isNull);
  });

  testWidgets('가격 단위를 모르는 바이낸스 코인은 가격 버튼을 누를 수 없다', (tester) async {
    stubOnlyCoin(
      exchangeId: 3,
      exchangeCode: 'BINANCE',
      walletId: 300,
      symbol: 'BTC',
      price: 87654.32,
    );
    await openDetail(tester, exchange: '바이낸스');
    await openSheet(tester, '매수');

    for (final icon in [LucideIcons.minus, LucideIcons.plus]) {
      final button = tester.widget<IconButton>(
        find.ancestor(
          of: inSheet(find.byIcon(icon)),
          matching: find.byType(IconButton),
        ),
      );
      expect(button.onPressed, isNull);
    }
    expect(priceText(tester), '87,654.32');
    expect(tester.takeException(), isNull);
  });

  testWidgets('시장가 매수 — 수량 칸이 사라지고 바디에 volume 이 없다', (tester) async {
    stubHistory('FILLED', []);
    stubHistory('PENDING', []);
    await openDetail(tester);
    await openSheet(tester, '매수');

    // 지정가(기본)에서는 가격·수량·총액 3칸이다.
    expect(inSheet(find.text('수량')), findsOneWidget);
    expect(inSheet(find.text('총액')), findsOneWidget);

    await tester.tap(inSheet(find.text('시장가')));
    await tester.pumpAndSettle();

    expect(inSheet(find.text('수량')), findsNothing);
    expect(inSheet(find.text('총액')), findsOneWidget);
    expect(inSheet(find.byType(TextField)), findsOneWidget);

    await tester.enterText(inSheet(find.byType(TextField)), '50000');
    await tester.pumpAndSettle();
    await tester.tap(inSheet(find.widgetWithText(FilledButton, '매수')));
    await tester.pumpAndSettle();

    final body = placedOrder();
    expect(body.containsKey('volume'), isFalse);
    expect(body['price'], 50000.0);
    expect(body['orderType'], 'MARKET');
    expect(body['side'], 'BUY');
    expect(body['walletId'], 100);
    expect(body['exchangeCoinId'], 1);
    // 멱등키는 UUID v4 다. 형식이 틀리면 서버가 500 을 낸다.
    expect(
      body['clientOrderId'],
      matches(
        r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
      ),
    );

    // 결과는 창 안에 남고, 창을 닫으면 내역이 체결 쪽을 보여 준다.
    expect(inSheet(find.text('매수 주문이 체결되었습니다.')), findsOneWidget);
    expect(
      inSheet(find.text('0.00052 BTC, 체결가 96,000,000 KRW')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('지정가 매도 — 수량을 넣으면 총액이 따라오고 둘 다 전송된다', (tester) async {
    stubHistory('FILLED', []);
    stubHistory('PENDING', []);
    await openDetail(tester);
    await openSheet(tester, '매도');

    final fields = inSheet(find.byType(TextField));
    await tester.enterText(fields.at(0), '96000000');
    await tester.pumpAndSettle();
    await tester.enterText(fields.at(1), '0.001');
    await tester.pumpAndSettle();

    // 총액 = 0.001 × 96,000,000 (지정가에서만 연동한다)
    expect(
      tester.widget<TextField>(fields.at(2)).controller?.text,
      '96,000',
    );

    await tester.tap(inSheet(find.widgetWithText(FilledButton, '매도')));
    await tester.pumpAndSettle();

    final body = placedOrder();
    expect(body['volume'], 0.001);
    expect(body['price'], 96000000.0);
    expect(body['orderType'], 'LIMIT');
    expect(body['side'], 'SELL');
    expect(tester.takeException(), isNull);
  });

  testWidgets('주문이 거절되면 창 안에 이유가 뜨고 입력은 그대로다', (tester) async {
    stubHistory('FILLED', []);
    stubHistory('PENDING', []);
    adapter.onPost(
      '/api/orders',
      (server) => server.reply(400, {
        'status': 400,
        'code': 'INSUFFICIENT_BALANCE',
        'message': '잔고가 부족합니다.',
        'data': null,
      }),
      data: Matchers.any,
    );
    await openDetail(tester);
    await openSheet(tester, '매수');
    await tester.tap(inSheet(find.text('시장가')));
    await tester.pumpAndSettle();
    await tester.enterText(inSheet(find.byType(TextField)), '50000');
    await tester.pumpAndSettle();
    await tester.tap(inSheet(find.widgetWithText(FilledButton, '매수')));
    await tester.pumpAndSettle();

    expect(inSheet(find.text('잔고가 부족합니다.')), findsOneWidget);
    expect(priceText(tester), '50000');
    expect(tester.takeException(), isNull);
  });

  testWidgets('미체결 주문이 있으면 미체결부터 보이고 취소하면 목록에서 사라진다', (tester) async {
    stubHistory('FILLED', []);
    stubHistory('PENDING', [pendingOrder(77, 90000000)]);
    adapter.onPost(
      '/api/orders/77/cancel',
      (server) =>
          server.reply(200, envelope({'orderId': 77, 'status': 'CANCELED'})),
      data: Matchers.any,
    );

    await openDetail(tester);
    expect(find.text('미체결 1'), findsOneWidget);
    expect(find.text('매수 90,000,000'), findsOneWidget);
    expect(find.text('지정가, 0.00100000 BTC'), findsOneWidget);

    await tester.tap(find.text('취소'));
    await tester.pumpAndSettle();

    final cancel = requests.lastWhere(
      (request) => request.path == '/api/orders/77/cancel',
    );
    expect((cancel.data as Map<String, dynamic>)['walletId'], 100);
    // 마지막 주문을 취소해도 체결 쪽으로 넘어가지 않는다.
    expect(find.text('미체결 주문이 없습니다.'), findsOneWidget);
    expect(find.text('주문을 취소했습니다.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('미체결 주문이 없으면 체결부터 보인다', (tester) async {
    stubHistory('PENDING', []);
    stubHistory('FILLED', [
      {
        ...pendingOrder(70, 0),
        'orderType': 'MARKET',
        'price': null,
        'filledPrice': 95000000.0,
        'filledAt': '2026-07-15T10:05:00',
      },
    ]);

    await openDetail(tester);
    expect(find.text('매수 95,000,000'), findsOneWidget);
    expect(find.text('시장가, 0.00100000 BTC'), findsOneWidget);
    expect(find.text('취소'), findsNothing);

    await tester.tap(find.text('미체결'));
    await tester.pumpAndSettle();
    expect(find.text('미체결 주문이 없습니다.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('아래로 내리면 다음 주문을 이어서 읽는다', (tester) async {
    stubHistory('FILLED', []);
    adapter
      ..onGet(
        '/api/orders',
        (server) => server.reply(
          200,
          envelope({
            'content': [
              for (var i = 0; i < 20; i++) pendingOrder(200 - i, 90000000.0 + i),
            ],
            'nextCursor': 181,
            'hasNext': true,
          }),
        ),
        queryParameters: {
          'walletId': 100,
          'exchangeCoinId': 1,
          'status': 'PENDING',
          'size': 20,
        },
      )
      ..onGet(
        '/api/orders',
        (server) => server.reply(
          200,
          envelope({
            'content': [pendingOrder(150, 80000000)],
            'nextCursor': null,
            'hasNext': false,
          }),
        ),
        queryParameters: {
          'walletId': 100,
          'exchangeCoinId': 1,
          'status': 'PENDING',
          'cursorOrderId': 181,
          'size': 20,
        },
      );

    await openDetail(tester);
    expect(find.text('미체결 20+'), findsOneWidget);
    expect(find.text('매수 80,000,000'), findsNothing);

    await tester.drag(find.text('미체결 20+'), const Offset(0, -2000));
    await tester.pumpAndSettle();

    expect(find.text('미체결 21'), findsOneWidget);
    expect(find.text('매수 80,000,000'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
