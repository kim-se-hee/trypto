## 도메인 모델

### Transfer (수정)
- 조회하는 지갑을 기준으로 상대 지갑을 판정한다. 출금이면 도착 지갑, 입금이면 출발 지갑이다

## task 목록

- [ ] Transfer 에 상대 지갑 판정 추가
- [ ] 송금 내역 조회 결과와 응답에 상대 지갑 추가

## API 명세

`GET /api/wallets/{walletId}/transfers?cursor=100&size=20&type=ALL`

### Path Parameters

| 파라미터 | 타입 | 필수 | 설명 |
|----------|------|------|------|
| walletId | Long | O | 지갑 ID |

### Query Parameters

| 파라미터 | 타입 | 필수 | 기본값 | 설명 |
|----------|------|------|--------|------|
| cursor | Long | X | null | 이전 페이지의 마지막 transferId (첫 페이지는 생략) |
| size | Integer | X | 20 | 페이지 크기 (1~50) |
| type | String | X | ALL | `ALL` \| `DEPOSIT` \| `WITHDRAW` |

### Response

```json
{
  "status": 200,
  "code": "SUCCESS",
  "message": "송금 내역을 조회했습니다.",
  "data": {
    "content": [
      {
        "transferId": 2,
        "type": "WITHDRAW",
        "counterpartWalletId": 20,
        "coinId": 1,
        "coinSymbol": "BTC",
        "amount": 0.005,
        "status": "SUCCESS",
        "createdAt": "2026-03-03T14:30:00",
        "completedAt": "2026-03-03T14:30:00"
      },
      {
        "transferId": 1,
        "type": "DEPOSIT",
        "counterpartWalletId": 30,
        "coinId": 1,
        "coinSymbol": "BTC",
        "amount": 0.005,
        "status": "SUCCESS",
        "createdAt": "2026-03-03T14:00:00",
        "completedAt": "2026-03-03T14:00:00"
      }
    ],
    "nextCursor": 1,
    "hasNext": false
  }
}
```

#### 응답 필드 설명

| 필드 | 설명 |
|------|------|
| type | `DEPOSIT`: 입금 (해당 지갑이 도착지), `WITHDRAW`: 출금 (해당 지갑이 출발지) |
| counterpartWalletId | 상대 지갑 ID. 출금이면 받은 지갑, 입금이면 보낸 지갑. 거래소 이름은 화면이 활성 라운드 조회의 지갑 목록에서 찾는다 |
| coinSymbol | 코인 심볼 (예: BTC, ETH). marketdata 컨텍스트에서 coinId로 조회한다 |
| completedAt | 송금이 완료(SUCCESS)된 시각 |
| nextCursor | 다음 페이지의 커서 값. 마지막 페이지이면 null |
| hasNext | 다음 페이지 존재 여부 |

### 에러 응답

| code | status | 설명 |
|------|--------|------|
| WALLET_NOT_FOUND | 404 | 지갑을 찾을 수 없음 |
