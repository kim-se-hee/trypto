# 바이낸스 (feature/collector-binance)

## REST API

### 24시간 티커 조회

- **URL:** `GET https://api.binance.com/api/v3/ticker/24hr`
- **인증:** 불필요 (공개 마켓 데이터)
- **응답 크기:** 2000+ 심볼을 포함하는 대형 JSON 배열
- **필터:** `symbol`이 `USDT`로 끝나는 항목만 사용

**응답 예시 (단일 항목):**

```json
{
  "symbol": "BTCUSDT",
  "priceChange": "400.50000000",
  "priceChangePercent": "1.230",
  "weightedAvgPrice": "32100.50000000",
  "prevClosePrice": "31883.00000000",
  "lastPrice": "32287.00000000",
  "lastQty": "0.01200000",
  "bidPrice": "32286.50000000",
  "bidQty": "1.50000000",
  "askPrice": "32287.50000000",
  "askQty": "0.80000000",
  "openPrice": "31886.50000000",
  "highPrice": "32310.00000000",
  "lowPrice": "31855.00000000",
  "volume": "24500.12300000",
  "quoteVolume": "786543210.50000000",
  "openTime": 1676878862000,
  "closeTime": 1676965262000,
  "firstId": 1234567890,
  "lastId": 1234599999,
  "count": 32109
}
```

**MarketInfo 변환:**

```
symbol: "BTCUSDT"
→ base: "BTC"           (symbol.replace("USDT", ""))
→ quote: "USDT"
→ pair: "BTC/USDT"
→ displayName: "BTC"    (바이낸스는 한글명 없음, base 심볼 사용)
→ tickSize: 0.01        (exchangeInfo 의 PRICE_FILTER.tickSize)
→ 캐시 키: "BINANCE:BTCUSDT"
```

> `replace("USDT", "")`는 안전하다. `1000SHIBUSDT` 같은 심볼에서도 `USDT`는 끝에만 나타난다.

### 상장 상태 조회 (exchangeInfo)

- **URL:** `GET https://api.binance.com/api/v3/exchangeInfo`
- **인증:** 불필요 (공개 마켓 데이터)
- **용도:** 심볼별 거래 상태(`status`)와 가격 단위(`tickSize`)를 제공한다. `ticker/24hr`에는 둘 다 없어, 거래중 마켓만 선별하고 가격 단위를 붙일 때 이 응답과 합쳐 쓴다. → [상장 상태 동기화](../market-status-sync.md)
- **필터:** `?symbolStatus=TRADING`로 거래중 심볼만 받을 수 있다.

**응답 예시 (`symbols` 배열의 단일 항목, 사용 필드만):**

```json
{
  "symbol": "BTCUSDT",
  "status": "TRADING",
  "filters": [
    {
      "filterType": "PRICE_FILTER",
      "tickSize": "0.01000000"
    }
  ]
}
```

- `status`: `TRADING`(정상 거래) / `HALT`·`BREAK`(거래 정지) 등. `TRADING`만 거래중으로 본다.
- 심볼이 이 응답에서 아예 사라지면 상장 폐지로 본다.
- `filters`: 심볼별 주문 규칙 목록. `filterType` 이 `PRICE_FILTER` 인 항목의 `tickSize` 가 주문 가격 단위다. 코인마다 다르고(BTC `0.01`, PEPE `0.00000001`) 바이낸스가 바꾸기도 한다. 항목이 없거나 `0` 이면 가격 단위를 모르는 것으로 보고 비워 둔다.

### 초기 스냅샷

REST 응답의 `lastPrice`와 `priceChangePercent`를 즉시 Redis에 저장하여, WebSocket 연결 전에도 시세를 제공한다.

```
ExchangeInitializer.loadAndConnectBinance():
  1. REST 호출 → USDT 필터 → MarketInfoCache 적재 + TickerRedisRepository.save()
  2. MarketMetadataRedisRepository.save()
  3. binanceWebSocketHandler.connect()
```

순서가 중요하다: 캐시 적재 + Redis 초기 스냅샷 저장이 완료된 후 WebSocket을 연결한다.

---

## WebSocket API

### 연결 정보

- **URL:** `wss://stream.binance.com:9443/ws/!miniTicker@arr`
- **프레임 유형:** 텍스트
- **구독 메시지:** 불필요 — URL 자체가 스트림을 지정
- **수신 주기:** ~1초마다 전체 심볼 배열 전송

> **`!ticker@arr` → `!miniTicker@arr` 전환:** `!ticker@arr` 스트림은 2026-03-26 폐기 예정이다. 공식 권장 대체 스트림인 `!miniTicker@arr`를 사용한다. `!miniTicker@arr`에는 `P`(priceChangePercent) 필드가 없으므로 `(c - o) / o`로 changeRate를 직접 계산한다.

### !miniTicker@arr 스트림

별도의 구독 메시지 없이 연결하면 자동으로 모든 심볼의 미니 티커가 배열로 수신된다. `!ticker@arr`보다 필드가 적어 대역폭이 절감된다.

### 응답 필드

| 필드 | 타입 | 설명 |
|------|------|------|
| `e` | String | 이벤트 타입 ("24hrMiniTicker") |
| `E` | Number | 이벤트 시각 (epoch ms) |
| `s` | String | 심볼 ("BTCUSDT") |
| `c` | String | 최종가 (종가) |
| `o` | String | 시가 |
| `h` | String | 고가 |
| `l` | String | 저가 |
| `v` | String | 기축 자산 거래량 |
| `q` | String | 호가 자산 거래대금 |

### 응답 예시

```json
[
  {
    "e": "24hrMiniTicker",
    "E": 1676965262000,
    "s": "BTCUSDT",
    "c": "32287.00000000",
    "o": "31886.50000000",
    "h": "32310.00000000",
    "l": "31855.00000000",
    "v": "24500.12300000",
    "q": "786543210.50000000"
  }
]
```

### 사용 필드 (5개만 역직렬화)

| 필드 | NormalizedTicker 매핑 |
|------|----------------------|
| `s` | base 추출 (`symbol.replace("USDT", "")`) |
| `c` | `lastPrice` (String → BigDecimal) |
| `o` | `changeRate` 계산에 사용: `(c - o) / o` |
| `q` | `quoteTurnover` (String → BigDecimal) |
| `E` | 무시, `System.currentTimeMillis()`로 `tsMs` 설정 |

### changeRate 계산

`!miniTicker@arr`에는 `P`(priceChangePercent) 필드가 없다. 시가(`o`)와 종가(`c`)를 사용하여 직접 계산한다.

### USDT 필터링

`!miniTicker@arr`는 **모든 심볼**을 전송한다 (2000+ 개). USDT 마켓만 처리해야 한다.

필터링 방법: `MarketInfoCache`에 USDT 마켓만 적재했으므로, 캐시에 존재하는 심볼만 처리한다.

### 배열 배치 처리

WebSocket이 ~1초마다 전체 심볼 배열을 전송하므로, 배열을 순회하며 동기적으로 처리한다.

---

## 업비트/빗썸과의 차이점

| 항목 | 업비트/빗썸 | 바이낸스 |
|------|------------|---------|
| 구독 방식 | 구독 메시지 전송 필요 | URL로 스트림 지정 (구독 불필요) |
| 수신 형식 | 개별 티커 객체 | 티커 배열 (~1초 주기) |
| 필터링 | 구독 시 코드 지정 | 수신 후 캐시 기반 필터링 |
| 변동률 | 비율 (0.0123) | `(c - o) / o`로 직접 계산 (`!miniTicker@arr`에 `P` 필드 없음) |
| 가격 타입 | BigDecimal | String → BigDecimal 변환 필요 |
| 프레임 유형 | 바이너리(업비트) / 텍스트(빗썸) | 텍스트 |
| 초기 스냅샷 | 불필요 | REST 응답으로 Redis 초기 적재 |
