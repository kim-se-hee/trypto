import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trypto/app.dart';
import 'package:trypto/core/api/api_client.dart';
import 'package:trypto/core/auth/session_store.dart';
import 'package:trypto/core/realtime/stomp_service.dart';
import 'package:trypto/core/router/router.dart';
import 'package:trypto/core/widgets/asset_summary.dart';
import 'package:trypto/features/market/coin_search_field.dart';

import '../support/fake_stomp.dart';

/// 잔고와 이체 내역을 기억하는 가짜 서버. 경로마다 실패시킬 수 있고 받은 요청을 적어 둔다.
class _Server implements HttpClientAdapter {
  List<(int, String, String, double)> coins = [
    (1, 'BTC', '비트코인', 2000.0),
    (2, 'ETH', '이더리움', 500.0),
    (3, 'XRP', '리플', 700.0),
    (4, 'DOGE', '도지코인', 200.0),
  ];

  List<int> exchangeIds = [1, 2, 3];
  bool hasRound = true;

  /// 실패시킬 경로의 끝부분.
  final Set<String> failing = {};
  final List<RequestOptions> requests = [];

  Map<String, (double, double)> balances = {'BTC': (1, 0), 'ETH': (2, 1)};
  double cash = 1000;
  double lockedCash = 500;

  /// 최근 것부터. (번호, 종류, 상대 지갑, 수량)
  List<(int, String, int, double)> transfers = [
    (12, 'WITHDRAW', 103, 3),
    (11, 'DEPOSIT', 102, 2),
  ];

  Iterable<RequestOptions> sent(String method, String pathEnd) =>
      requests.where((it) => it.method == method && it.path.endsWith(pathEnd));

  Object? _answer(RequestOptions request) {
    final path = request.path;
    final query = request.queryParameters;
    if (path == '/api/users/me') {
      return {
        'userId': 1,
        'nickname': '테스터',
        'createdAt': '2026-07-01T09:00:00',
      };
    }
    if (path == '/api/rounds/summary') return {'totalRoundCount': 1};
    if (path == '/api/rounds/active') {
      return {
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
          for (final id in exchangeIds)
            {'walletId': 100 + id, 'exchangeId': id},
        ],
      };
    }
    if (path.endsWith('/coins')) {
      final isUpbit = path.contains('/1/');
      return [
        for (final (id, symbol, name, price) in coins)
          // 리플은 업비트에만 있고, 도지코인은 빗썸에 없다.
          if (isUpbit || id < 3 || (id == 4 && path.contains('/3/')))
            {
              'exchangeCoinId': id,
              'coinId': id,
              'coinSymbol': symbol,
              'coinName': name,
              'price': price,
              'changeRate': 0.0,
              'volume': 1.0,
            },
      ];
    }
    if (path.endsWith('/balances')) {
      final isUpbit = path.contains('/101/');
      return {
        'exchangeId': isUpbit ? 1 : 3,
        'baseCurrencySymbol': path.contains('/103/') ? 'USDT' : 'KRW',
        'baseCurrencyAvailable': isUpbit ? cash : 70.0,
        'baseCurrencyLocked': isUpbit ? lockedCash : 0.0,
        'balances': [
          if (isUpbit)
            for (final (id, symbol, _, _) in coins)
              if (balances[symbol] case (final available, final locked))
                {'coinId': id, 'available': available, 'locked': locked},
        ],
      };
    }
    if (path == '/api/transfers') {
      return {'transferId': 99, 'status': 'SUCCESS'};
    }
    if (path.endsWith('/transfers')) {
      final cursor = query['cursorTransferId'] as int?;
      final size = query['size'] as int;
      final matched = transfers.where(
        (it) =>
            path.contains('/101/') &&
            (query['type'] == null || query['type'] == it.$2) &&
            (cursor == null || it.$1 < cursor),
      );
      final page = matched.take(size).toList();
      final hasNext = matched.length > size;
      return {
        'content': [
          for (final (id, type, counterpart, amount) in page)
            {
              'transferId': id,
              'type': type,
              'counterpartWalletId': counterpart,
              'coinId': 2,
              'coinSymbol': 'ETH',
              'amount': amount,
              'status': 'SUCCESS',
              'createdAt': '2026-12-21T09:40:00',
              'completedAt': '2026-12-21T09:40:00',
            },
        ],
        'nextCursor': hasNext ? page.last.$1 : null,
        'hasNext': hasNext,
      };
    }
    return {'content': <Object>[], 'nextCursor': null, 'hasNext': false};
  }

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final (status, code, data) = switch (options.path) {
      '/api/rounds/active' when !hasRound => (404, 'ROUND_NOT_ACTIVE', null),
      final path when failing.any(path.endsWith) => (
        500,
        'INTERNAL_SERVER_ERROR',
        null,
      ),
      _ => (200, 'SUCCESS', _answer(options)),
    };
    return ResponseBody.fromString(
      jsonEncode({'status': status, 'code': code, 'message': '', 'data': data}),
      status,
      headers: {
        'content-type': ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _Server server;
  late FakeStompService stomp;
  late ProviderContainer container;

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    server = _Server();
    stomp = FakeStompService();
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> open(
    WidgetTester tester, {
    String path = '/wallet',
    Size size = const Size(390, 1600),
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final store = SessionStore();
    await store.save('session-id');
    final expiry = SessionExpiryNotifier();
    final dio = buildDio(
      store: store,
      expiry: expiry,
      baseUrl: 'http://test.local',
    )..httpClientAdapter = server;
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

  Finder total(String text) => find.text(text, findRichText: true);

  double top(WidgetTester tester, String text) =>
      tester.getTopLeft(find.text(text)).dy;

  Finder inSheet(Finder finder) =>
      find.descendant(of: find.byType(BottomSheet), matching: finder);

  FilledButton submitButton(WidgetTester tester) => tester.widget<FilledButton>(
    inSheet(find.widgetWithText(FilledButton, '출금하기')),
  );

  Future<void> openSheet(WidgetTester tester, String coinName) async {
    await tester.tap(find.text(coinName));
    await settle(tester);
  }

  Future<void> withdraw(WidgetTester tester, String amount) async {
    await tester.enterText(inSheet(find.byType(TextField)), amount);
    await tester.pump();
    await tester.tap(inSheet(find.text('출금하기')));
    await settle(tester);
  }

  testWidgets('총 자산은 현금과 모든 코인을 더하고, 가진 코인부터 평가금액 순으로 놓는다', (tester) async {
    await open(tester);

    // 1,500 + 비트코인 2,000 + 이더리움 3 × 500
    expect(total('5,000 원'), findsOneWidget);
    expect(find.text('1,500원'), findsOneWidget);
    expect(find.text('사용 가능 2'), findsOneWidget);
    expect(find.text('—'), findsNWidgets(2));
    expect(top(tester, '비트코인'), lessThan(top(tester, '이더리움')));
    expect(top(tester, '이더리움'), lessThan(top(tester, '리플')));
    expect(tester.takeException(), isNull);
  });

  testWidgets('실시간 시세가 오면 총 자산과 순서가 따라 바뀐다', (tester) async {
    await open(tester);

    stomp.emit(
      '/topic/tickers.1',
      jsonEncode([
        {
          'coinId': 2,
          'symbol': 'ETH',
          'price': 1000,
          'changeRate': 0,
          'quoteTurnover': 0,
          'timestamp': 1,
        },
      ]),
    );
    await tester.pump();

    expect(total('6,500 원'), findsOneWidget);
    expect(top(tester, '이더리움'), lessThan(top(tester, '비트코인')));
  });

  testWidgets('검색과 소액 제외로 목록을 거른다', (tester) async {
    server.balances = {'BTC': (1, 0), 'DOGE': (1, 0)};
    await open(tester);

    await tester.tap(find.text('소액 제외'));
    await tester.pump();
    expect(find.text('비트코인'), findsOneWidget);
    expect(find.text('도지코인'), findsNothing);

    await tester.enterText(find.byType(CoinSearchField), 'ㄷㅈ');
    await tester.pump();
    expect(find.text('검색 결과가 없습니다.'), findsOneWidget);

    await tester.tap(find.text('소액 제외'));
    await tester.pump();
    expect(find.text('도지코인'), findsOneWidget);
  });

  testWidgets('금액을 숨기면 거래소를 옮겨도 숨긴 채로 둔다', (tester) async {
    await open(tester);

    await tester.tap(find.byTooltip('금액 숨기기'));
    await tester.pump();
    expect(total('5,000 원'), findsNothing);
    expect(total(hiddenAmount), findsNWidgets(4));

    await tester.tap(find.text('바이낸스'));
    await settle(tester);
    expect(total(hiddenAmount), findsNWidgets(4));
    expect(stomp.destinations, ['/topic/tickers.3']);

    await tester.tap(find.byTooltip('금액 보이기'));
    await tester.pump();
    expect(total(r'$70.00'), findsNWidgets(3)); // 총 자산, 보유, 사용 가능
  });

  testWidgets('출금하면 잔고가 줄고 내역 맨 앞에 들어가며 창은 그대로 있다', (tester) async {
    await open(tester);
    await openSheet(tester, '이더리움');
    expect(find.text('ETH 출금'), findsOneWidget);

    await tester.tap(inSheet(find.text('바이낸스')));
    await tester.pump();
    await withdraw(tester, '0.5');

    final body = server.sent('POST', '/api/transfers').single.data as Map;
    expect(body['fromWalletId'], 101);
    expect(body['toWalletId'], 103);
    expect(body['coinId'], 2);
    expect(body['amount'], 0.5);

    expect(find.text('출금이 완료되었습니다.'), findsOneWidget);
    expect(find.text('바이낸스로 0.5 ETH'), findsOneWidget);
    expect(inSheet(find.text('1.5 ETH')), findsOneWidget);

    await tester.tapAt(const Offset(20, 20));
    await settle(tester);
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text('사용 가능 1.5'), findsOneWidget);
    expect(total('4,750 원'), findsOneWidget);
    expect(top(tester, '\u22120.5 ETH'), lessThan(top(tester, '\u22123 ETH')));
    // 다시 받지 않고 화면에서만 고친다.
    expect(server.sent('GET', '/101/balances'), hasLength(1));
  });

  testWidgets('수량이 없거나 많으면 보내지 않고, 최대를 누르면 전부 채운다', (tester) async {
    await open(tester);
    await openSheet(tester, '이더리움');

    await withdraw(tester, '');
    expect(find.text('수량을 입력해 주세요.'), findsOneWidget);
    await withdraw(tester, '2.1');
    expect(find.text('출금 가능 수량보다 많습니다.'), findsOneWidget);
    expect(server.sent('POST', '/api/transfers'), isEmpty);

    await tester.tap(inSheet(find.text('최대')));
    await tester.pump();
    expect(find.text('출금 가능 수량보다 많습니다.'), findsNothing);
    await tester.tap(inSheet(find.text('출금하기')));
    await settle(tester);
    expect(
      (server.sent('POST', '/api/transfers').single.data as Map)['amount'],
      2.0,
    );
    expect(submitButton(tester).onPressed, isNull);
  });

  testWidgets('실패한 뒤 같은 내용으로 다시 보내면 같은 키를 쓰고, 내용이 바뀌면 새 키를 쓴다', (tester) async {
    server.failing.add('/api/transfers');
    await open(tester);
    await openSheet(tester, '이더리움');

    await withdraw(tester, '1');
    await withdraw(tester, '1');
    await withdraw(tester, '0.4');
    server.failing.clear();
    await withdraw(tester, '0.4');
    await withdraw(tester, '0.4');

    final keys = [
      for (final request in server.sent('POST', '/api/transfers'))
        (request.data as Map)['idempotencyKey'],
    ];
    expect(keys[1], keys[0]);
    expect(keys[2], isNot(keys[0]));
    expect(keys[3], keys[2]);
    // 성공한 뒤의 출금은 내용이 같아도 새 출금이다.
    expect(keys[4], isNot(keys[3]));
  });

  testWidgets('상장되지 않은 거래소는 고를 수 없고 왜인지 적는다', (tester) async {
    server.balances = {'XRP': (5, 0), 'DOGE': (5, 0)};
    await open(tester);

    await openSheet(tester, '도지코인');
    expect(find.text('빗썸에는 상장되지 않은 코인입니다.'), findsOneWidget);
    await tester.tap(inSheet(find.text('빗썸')));
    await withdraw(tester, '1');
    expect(
      (server.sent('POST', '/api/transfers').single.data as Map)['toWalletId'],
      103,
    );
    await tester.tapAt(const Offset(20, 20));
    await settle(tester);

    await openSheet(tester, '리플');
    expect(find.text('빗썸, 바이낸스에는 상장되지 않은 코인입니다.'), findsOneWidget);
    expect(submitButton(tester).onPressed, isNull);
  });

  testWidgets('지갑이 하나뿐이면 보낼 곳이 없다고 알린다', (tester) async {
    server.exchangeIds = [1];
    await open(tester);
    await openSheet(tester, '비트코인');

    expect(find.text('보낼 수 있는 다른 거래소가 없습니다.'), findsOneWidget);
    expect(submitButton(tester).onPressed, isNull);
  });

  testWidgets('이체 내역은 상대 거래소와 함께 나오고 입금과 출금으로 거를 수 있다', (tester) async {
    await open(tester);

    expect(find.text('바이낸스로 출금'), findsOneWidget);
    expect(find.text('빗썸에서 입금'), findsOneWidget);
    expect(find.text('12월 21일 09:40'), findsNWidgets(2));
    expect(find.text('\u22123 ETH'), findsOneWidget);
    expect(find.text('+2 ETH'), findsOneWidget);

    await tester.tap(find.text('입금'));
    await settle(tester);
    expect(find.text('바이낸스로 출금'), findsNothing);
    expect(find.text('빗썸에서 입금'), findsOneWidget);

    server.transfers = [];
    await tester.tap(find.text('출금'));
    await settle(tester);
    expect(find.text('출금한 내역이 없습니다.'), findsOneWidget);
  });

  testWidgets('아래로 내리면 내역을 이어 받고, 실패하면 다시 시도할 수 있다', (tester) async {
    server.transfers = [
      for (var id = 45; id > 0; id--) (id, 'DEPOSIT', 102, id.toDouble()),
    ];
    await open(tester, size: const Size(390, 844));
    Future<void> toEnd() async {
      final page = tester.state<ScrollableState>(
        find
            .descendant(
              of: find.byType(RefreshIndicator).hitTestable(),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      page.position.jumpTo(page.position.maxScrollExtent);
      await settle(tester);
    }

    expect(server.sent('GET', '/101/transfers'), hasLength(1));
    await toEnd();
    expect(
      server
          .sent('GET', '/101/transfers')
          .last
          .queryParameters['cursorTransferId'],
      26,
    );

    server.failing.add('/101/transfers');
    await toEnd();
    expect(find.text('내역을 더 불러오지 못했습니다.'), findsOneWidget);

    server.failing.clear();
    await tester.ensureVisible(find.text('다시 시도'));
    await tester.tap(find.text('다시 시도'));
    await settle(tester);
    await toEnd();
    expect(find.text('+1 ETH'), findsOneWidget);
    expect(find.text('+45 ETH', skipOffstage: false), findsOneWidget);
  });

  testWidgets('자산 목록은 카드 안에서 스크롤하고 끝에 닿으면 화면이 이어서 움직인다', (tester) async {
    server.coins = [
      for (var id = 1; id <= 12; id++) (id, 'COIN$id', '코인$id', 100.0),
    ];
    server.balances = {};
    await open(tester, size: const Size(390, 844));
    final list = find.ancestor(
      of: find.text('코인1'),
      matching: find.byType(ListView),
    );
    final before = top(tester, '자산 목록');

    await tester.drag(list.first, const Offset(0, -200));
    await settle(tester);
    expect(find.text('코인1').hitTestable(), findsNothing);
    expect(top(tester, '자산 목록'), before);

    await tester.drag(find.text('코인6'), const Offset(0, -250));
    await settle(tester);
    await tester.drag(find.text('코인10'), const Offset(0, -150));
    await settle(tester);
    expect(find.text('코인12').hitTestable(), findsOneWidget);
    expect(top(tester, '자산 목록'), lessThan(before - 50));
  });

  testWidgets('내역만 못 불러와도 잔고는 보이고, 잔고를 못 불러오면 다시 시도하게 한다', (tester) async {
    server.failing.add('/101/transfers');
    await open(tester);
    expect(total('5,000 원'), findsOneWidget);
    server.failing.clear();
    await tester.tap(find.text('다시 시도'));
    await settle(tester);
    expect(find.text('빗썸에서 입금'), findsOneWidget);

    server.failing.add('/103/balances');
    await tester.tap(find.text('바이낸스'));
    await settle(tester);
    expect(find.text('잔고를 불러오지 못했습니다'), findsOneWidget);
    server.failing.clear();
    await tester.tap(find.text('다시 시도'));
    await settle(tester);
    expect(total(r'$70.00'), findsNWidgets(3));
  });

  testWidgets('다른 탭에 다녀오면 잔고와 내역을 다시 받는다', (tester) async {
    await open(tester);

    container.read(routerProvider).go('/ranking');
    await settle(tester);
    expect(stomp.destinations, isEmpty);

    server
      ..cash = 7000
      ..transfers = [];
    container.read(routerProvider).go('/wallet');
    await settle(tester);

    expect(total('11,000 원'), findsOneWidget);
    expect(find.text('이체 내역이 없습니다.'), findsOneWidget);
  });

  testWidgets('라운드가 없으면 새 라운드를 시작하라고 안내한다', (tester) async {
    server.hasRound = false;
    await open(tester);

    expect(find.text('진행 중인 라운드가 없습니다'), findsOneWidget);
    expect(find.text('업비트'), findsNothing);
    expect(server.sent('GET', '/balances'), isEmpty);
  });

  testWidgets('좁은 폰에서 수량과 금액이 커도 넘치지 않는다', (tester) async {
    server
      ..cash = 123456789012
      ..balances = {
        'BTC': (123.45678901, 12.34567891),
        'DOGE': (12345678.90123456, 1234567.8901),
      };
    await open(tester, size: const Size(320, 1600));
    await openSheet(tester, '도지코인');

    expect(tester.takeException(), isNull);
  });
}
