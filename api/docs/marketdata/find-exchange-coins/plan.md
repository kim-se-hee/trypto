## API 명세

`GET /api/exchanges/{exchangeId}/coins`

### Path Parameters

| 필드 | 타입 | 필수 | 설명 |
|------|------|------|------|
| exchangeId | Long | O | 거래소 ID |

### Response

```json
{
  "status": 200,
  "code": "SUCCESS",
  "message": "거래소 상장 코인 목록을 조회했습니다.",
  "data": [
    {
      "exchangeCoinId": 101,
      "coinId": 1,
      "coinSymbol": "BTC",
      "coinName": "BTC",
      "price": 87654.32,
      "changeRate": 0.0123,
      "volume": 786543210.5,
      "tickSize": 0.01
    },
    {
      "exchangeCoinId": 102,
      "coinId": 2,
      "coinSymbol": "ETH",
      "coinName": "ETH",
      "price": 2954.1,
      "changeRate": -0.0045,
      "volume": 412345678.9,
      "tickSize": 0.01
    }
  ]
}
```

| 필드 | 타입 | 설명 |
|------|------|------|
| exchangeCoinId | Long | 거래소 내 코인 ID |
| coinId | Long | 코인 ID |
| coinSymbol | String | 코인 심볼 |
| coinName | String | 거래소 표시명 |
| price | BigDecimal | 현재가. 시세가 없으면 0 |
| changeRate | BigDecimal | 등락률(비율). +1.23%면 0.0123 |
| volume | BigDecimal | 24시간 누적 거래대금 |
| tickSize | BigDecimal | 주문 가격 단위. 바이낸스 코인만 값이 있고, 업비트·빗썸이거나 단위를 모르는 코인이면 null |

`tickSize` 는 DB 에 저장하지 않고 조회할 때마다 Redis `market-meta:{exchange}` 에서 읽는다. 키 형식은 [docs/contracts/redis-marketdata.md](../../../../docs/contracts/redis-marketdata.md) 의 *마켓 메타데이터* 절 참조.

### 에러 응답

| code | status | 설명 |
|------|--------|------|
| EXCHANGE_NOT_FOUND | 404 | 거래소를 찾을 수 없음 |
