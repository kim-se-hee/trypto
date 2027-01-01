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
import 'package:trypto/features/ranking/podium.dart';
import 'package:trypto/features/ranking/ranker_holdings.dart';
import 'package:trypto/features/ranking/ranking_list.dart';

import '../support/fake_stomp.dart';

const _myUserId = 1;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SessionStore store;
  late SessionExpiryNotifier expiry;
  late Dio dio;
  late DioAdapter adapter;
  late ProviderContainer container;
  late List<RequestOptions> requests;

  Map<String, dynamic> envelope(Object? data) => {
    'status': 200,
    'code': 'SUCCESS',
    'message': '',
    'data': data,
  };

  void onGet(String path, Object? data, {Map<String, dynamic>? query}) =>
      adapter.onGet(
        path,
        (server) => server.reply(200, envelope(data)),
        queryParameters: query,
      );

  void failGet(
    String path, {
    int status = 500,
    String code = 'INTERNAL_SERVER_ERROR',
    Map<String, dynamic>? query,
  }) => adapter.onGet(
    path,
    (server) => server.reply(status, {
      'status': status,
      'code': code,
      'message': '',
      'data': null,
    }),
    queryParameters: query,
  );

  Map<String, dynamic> ranker(int rank, {int? userId, double? profitRate}) => {
    'rank': rank,
    'userId': userId ?? 100 + rank,
    'nickname': '랭커$rank',
    'profitRate': profitRate ?? 50.0 - rank,
    'tradeCount': 12,
  };

  Map<String, dynamic> page(
    List<Map<String, dynamic>> content, {
    int? nextCursor,
  }) => {
    'content': content,
    'nextCursor': nextCursor,
    'hasNext': nextCursor != null,
  };

  Map<String, dynamic> myRank(int rank) => {
    'rank': rank,
    'nickname': '테스터',
    'profitRate': 0.84,
    'tradeCount': 3,
  };

  void stubHoldings(int userId, List<(String, String, double, double)> coins) =>
      onGet('/api/rankings/$userId/portfolio', {
        'userId': userId,
        'nickname': '',
        'rank': 1,
        'profitRate': 1.0,
        'holdings': [
          for (final (symbol, exchange, ratio, profit) in coins)
            {
              'coinSymbol': symbol,
              'exchangeName': exchange,
              'assetRatio': ratio,
              'profitRate': profit,
            },
        ],
      });

  int calls(String path) =>
      requests.where((request) => request.path == path).length;

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    store = SessionStore();
    expiry = SessionExpiryNotifier();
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

    onGet('/api/users/me', {
      'userId': _myUserId,
      'nickname': '테스터',
      'createdAt': '2026-07-01T09:00:00',
    });
    failGet('/api/rounds/active', status: 409, code: 'ROUND_NOT_ACTIVE');
    onGet('/api/rounds/summary', {'totalRoundCount': 1});
    for (final exchangeId in [1, 2, 3]) {
      onGet('/api/exchanges/$exchangeId/coins', <Object>[]);
    }

    onGet(
      '/api/rankings',
      page([for (var rank = 1; rank <= 6; rank++) ranker(rank)], nextCursor: 6),
    );
    onGet('/api/rankings/me', myRank(34));
    onGet('/api/rankings/stats', {
      'totalParticipants': 1280,
      'maxProfitRate': 49.0,
      'avgProfitRate': -0.21,
    });
    stubHoldings(101, [
      ('DOGE', 'BINANCE', 0.8, 0),
      ('BTC', 'UPBIT', 45.2, 9.41),
      ('ETH', 'BITHUMB', 5.5, -1.84),
    ]);
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> open(WidgetTester tester, [String path = '/ranking']) async {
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
    container.read(routerProvider).go(path);
    await settle(tester);
  }

  Finder inList(String text) =>
      find.descendant(of: find.byType(RankingList), matching: find.text(text));
  Finder inPodium(String text) =>
      find.descendant(of: find.byType(Podium), matching: find.text(text));
  Finder inSheet(String text) =>
      find.descendant(of: find.byType(BottomSheet), matching: find.text(text));

  testWidgets('1위부터 3위는 시상대에, 나머지는 순위표에 나온다', (tester) async {
    await open(tester);

    for (final rank in [1, 2, 3]) {
      expect(inPodium('랭커$rank'), findsOneWidget);
      expect(inList('랭커$rank'), findsNothing);
    }
    for (final rank in [4, 5, 6]) {
      expect(inList('랭커$rank'), findsOneWidget);
    }
    // 1위가 가운데에 가장 높이 선다.
    final first = tester.getCenter(inPodium('랭커1'));
    final second = tester.getCenter(inPodium('랭커2'));
    final third = tester.getCenter(inPodium('랭커3'));
    expect(second.dx, lessThan(first.dx));
    expect(first.dx, lessThan(third.dx));
    expect(first.dy, lessThan(second.dy));
    expect(second.dy, lessThan(third.dy));

    expect(find.text('1,280명'), findsOneWidget);
    expect(find.text('−0.21%'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  group('내 순위', () {
    testWidgets('맨 위에 붙여 둔다', (tester) async {
      await open(tester);

      expect(inList('34'), findsOneWidget);
      expect(inList('나'), findsOneWidget);
      expect(
        tester.getCenter(inList('테스터')).dy,
        lessThan(tester.getCenter(inList('랭커4')).dy),
      );
    });

    testWidgets('목록 첫 줄이 나면 한 번만 적는다', (tester) async {
      onGet(
        '/api/rankings',
        page([
          for (var rank = 1; rank <= 6; rank++)
            ranker(rank, userId: rank == 4 ? _myUserId : null),
        ]),
      );
      onGet('/api/rankings/me', myRank(4));
      await open(tester);

      expect(inList('나'), findsOneWidget);
      expect(inList('4'), findsOneWidget);
    });

    testWidgets('순위가 없으면 언제 오르는지 알려 준다', (tester) async {
      onGet('/api/rankings/me', null);
      await open(tester, '/ranking?period=weekly');

      expect(find.textContaining('라운드를 시작한 지 7일이 지나고'), findsOneWidget);
    });

    testWidgets('내 순위와 통계만 못 받아오면 순위표는 그대로 보인다', (tester) async {
      failGet('/api/rankings/me');
      failGet('/api/rankings/stats');
      await open(tester);

      expect(find.text('내 순위를 불러오지 못했습니다.'), findsOneWidget);
      expect(find.text('통계를 불러오지 못했습니다.'), findsOneWidget);
      expect(inList('랭커4'), findsOneWidget);
    });
  });

  group('보유 코인', () {
    testWidgets('1위의 코인을 비율이 큰 순서로 보여 준다', (tester) async {
      await open(tester);

      expect(find.text('1위가 가진 코인'), findsOneWidget);
      expect(find.text('업비트'), findsOneWidget);
      // 1% 가 안 되는 비율도 퍼센트 값 그대로다.
      expect(find.text('0.8%'), findsOneWidget);
      final tops = [
        for (final symbol in ['BTC', 'ETH', 'DOGE'])
          tester.getCenter(find.text(symbol)).dy,
      ];
      expect(tops, [...tops]..sort());

      // 막대는 모두 왼쪽에서 시작하고, 가장 큰 비율을 꽉 찬 길이로 본다.
      final bars = find.descendant(
        of: find.byType(FractionallySizedBox),
        matching: find.byType(Container),
      );
      final full = tester.getRect(bars.at(0));
      final half = tester.getRect(bars.at(1));
      expect(half.left, full.left);
      expect(half.width, closeTo(full.width * 5.5 / 45.2, 0.01));
    });

    testWidgets('사람을 누르면 그 사람의 코인이 창으로 뜬다', (tester) async {
      stubHoldings(105, [('XRP', 'BITHUMB', 30, 2)]);
      await open(tester);

      await tester.tap(inList('랭커5'));
      await settle(tester);

      expect(inSheet('5위가 가진 코인'), findsOneWidget);
      expect(inSheet('XRP'), findsOneWidget);
      // 화면 안의 판은 1위 그대로다.
      expect(find.text('1위가 가진 코인'), findsOneWidget);
    });

    testWidgets('101위부터는 요청하지 않고 공개 범위를 알려 준다', (tester) async {
      onGet('/api/rankings/me', myRank(101));
      await open(tester);

      await tester.tap(inList('테스터'));
      await settle(tester);

      expect(inSheet('보유 코인은 100위까지 공개됩니다.'), findsOneWidget);
      expect(calls('/api/rankings/$_myUserId/portfolio'), 0);
    });

    testWidgets('라운드가 끝난 사람은 그렇게 알려 준다', (tester) async {
      failGet(
        '/api/rankings/101/portfolio',
        status: 409,
        code: 'ROUND_NOT_ACTIVE',
      );
      await open(tester);

      expect(find.text('진행 중인 라운드가 없습니다.'), findsOneWidget);
    });

    testWidgets('못 받아오면 다시 시도할 수 있다', (tester) async {
      failGet('/api/rankings/101/portfolio');
      await open(tester);
      expect(find.text('보유 코인을 불러오지 못했습니다.'), findsOneWidget);

      stubHoldings(101, [('BTC', 'UPBIT', 45.2, 9.41)]);
      await tester.tap(
        find.descendant(
          of: find.byType(RankerHoldings),
          matching: find.text('다시 시도'),
        ),
      );
      await settle(tester);

      expect(find.text('BTC'), findsOneWidget);
      expect(find.text('보유 코인을 불러오지 못했습니다.'), findsNothing);
    });
  });

  group('더보기', () {
    const nextPage = {'period': 'DAILY', 'cursorRank': 6, 'size': 20};

    testWidgets('누르면 다음 순위가 이어지고, 더 없으면 버튼이 사라진다', (tester) async {
      onGet('/api/rankings', page([ranker(7), ranker(8)]), query: nextPage);
      await open(tester);

      await tester.tap(find.text('랭킹 더보기'));
      await settle(tester);

      expect(inList('랭커4'), findsOneWidget);
      expect(inList('랭커8'), findsOneWidget);
      expect(find.text('랭킹 더보기'), findsNothing);
    });

    testWidgets('실패하면 알려 주고, 다시 누를 때만 또 요청한다', (tester) async {
      failGet('/api/rankings', query: nextPage);
      await open(tester);

      await tester.tap(find.text('랭킹 더보기'));
      await settle(tester);
      expect(find.text('순위를 더 불러오지 못했습니다.'), findsOneWidget);
      expect(inList('랭커4'), findsOneWidget);

      await tester.drag(find.byType(ListView).last, const Offset(0, -200));
      await settle(tester);
      expect(calls('/api/rankings'), 2);

      onGet('/api/rankings', page([ranker(7)]), query: nextPage);
      await tester.tap(find.text('랭킹 더보기'));
      await settle(tester);
      expect(calls('/api/rankings'), 3);
      expect(inList('랭커7'), findsOneWidget);
      expect(find.text('순위를 더 불러오지 못했습니다.'), findsNothing);
    });
  });

  testWidgets('기간을 바꾸면 그 기간의 순위를 받는다', (tester) async {
    await open(tester);

    await tester.tap(find.text('월간'));
    await settle(tester);

    expect(find.text('월간 수익률 기준 순위'), findsOneWidget);
    expect(find.text('월간 통계'), findsOneWidget);
    expect(requests.last.queryParameters['period'], 'MONTHLY');
  });

  testWidgets('집계된 랭킹이 없으면 마켓으로 안내한다', (tester) async {
    onGet('/api/rankings', page([]));
    await open(tester);

    expect(find.text('아직 집계된 랭킹이 없습니다'), findsOneWidget);
    await tester.tap(find.text('거래하러 가기'));
    await settle(tester);
    expect(
      container
          .read(routerProvider)
          .routerDelegate
          .currentConfiguration
          .uri
          .path,
      '/market',
    );
  });

  testWidgets('랭킹을 못 받아오면 다시 시도할 수 있다', (tester) async {
    failGet('/api/rankings');
    await open(tester);
    expect(find.text('랭킹을 불러오지 못했습니다'), findsOneWidget);

    onGet('/api/rankings', page([ranker(1), ranker(2)]));
    await tester.tap(find.text('다시 시도'));
    await settle(tester);

    expect(inPodium('랭커1'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
