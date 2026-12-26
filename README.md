<div align="center">

<img width="112" alt="favicon" src="frontend/public/favicon.svg" />

# trypto

**어느 거래소든 제대로 연습하는 코인 모의투자**

<a href="https://trypto.trade"><img src="https://img.shields.io/badge/서비스_체험하기-0DA6AC?style=for-the-badge&logo=data%3Aimage%2Fsvg%2Bxml%3Bbase64%2CPHN2ZyB4bWxucz0iaHR0cDovL3d3dy53My5vcmcvMjAwMC9zdmciIHZpZXdCb3g9IjAgMCAxMjAgMTIwIj4gPHBhdGggZD0iTTEyLDEwMCBDMjQsOTQgMjAsODAgMzQsNzQiIGZpbGw9Im5vbmUiIHN0cm9rZT0iI0Y4RjdGNCIgc3Ryb2tlLXdpZHRoPSI0LjUiIHN0cm9rZS1saW5lY2FwPSJyb3VuZCIgc3Ryb2tlLWRhc2hhcnJheT0iMC41IDkuNSIgb3BhY2l0eT0iMC45Ii8%2BIDxwb2x5Z29uIHBvaW50cz0iOTYsMzIgMTYsNjAgNTIsNjQiIGZpbGw9IiNGOEY3RjQiIHN0cm9rZT0iI0Y4RjdGNCIgc3Ryb2tlLXdpZHRoPSI4IiBzdHJva2UtbGluZWpvaW49InJvdW5kIi8%2BIDxwb2x5Z29uIHBvaW50cz0iOTYsMzIgNTIsNjQgNTgsOTIiIGZpbGw9IiNGOEY3RjQiIHN0cm9rZT0iI0Y4RjdGNCIgc3Ryb2tlLXdpZHRoPSI4IiBzdHJva2UtbGluZWpvaW49InJvdW5kIiBvcGFjaXR5PSIwLjcyIi8%2BIDxwYXRoIGQ9Ik05MSwzNiBMNTcsNjEiIGZpbGw9Im5vbmUiIHN0cm9rZT0iIzBEQTZBQyIgc3Ryb2tlLXdpZHRoPSIzLjUiIHN0cm9rZS1saW5lY2FwPSJyb3VuZCIvPiA8L3N2Zz4%3D" alt="서비스 체험하기" /></a>
<a href="https://youtu.be/C9yJkSuNCUE"><img src="https://img.shields.io/badge/3분_데모-FF0000?style=for-the-badge&logo=youtube&logoColor=white" alt="3분 데모" /></a>

</div>

코인 투자는 시작부터 막막합니다.

- 높은 진입 장벽: 해외 거래소나 DEX 에 투자하려면 거래소마다 맞는 지갑을 만들고 네트워크를 골라야 해서 어렵습니다.
- 부족한 연습 환경: 고위험 자산인 만큼 충분히 연습해 보고 싶지만 연습할 곳도 잘하고 있는지 확인할 방법도 마땅치 않습니다.

trypto 는 송금 없이 어느 거래소든 바로 투자해 보고 정해 둔 원칙을 지켰는지 복기로 확인하게 합니다.
이를 통해 사용자가 실제로 투자할 때 경험 부족으로 인한 손실은 최소화하고 수익은 극대화하는 것이 목표입니다.

현재 업비트 · 빗썸 · 바이낸스 거래를 연습할 수 있으며 앞으로 DEX 까지 연습 범위를 넓혀 누구나 후회 없는 투자를 할 수 있도록 돕고자 합니다.

---

## 주요 기능

| 실시간 시세 · 차트 | 모의 매매 | 원칙 있는 투자 |
|:---:|:---:|:---:|
| <img width="260" alt="feature-market" src="https://github.com/user-attachments/assets/75e0735d-f926-4ef1-a1b2-11b5a98d3ae5" /> | <img width="260" alt="feature-order" src="https://github.com/user-attachments/assets/7e1cd800-d6cf-42a7-98da-3bb0f6d7739b" /> | <img width="260" alt="feature-round" src="https://github.com/user-attachments/assets/18f70f53-a42c-4307-bc6b-807c5888a745" /> |
| 현재가와 등락률을 실시간으로 갱신하고<br/>1분봉부터 월봉까지 캔들 차트로 보여줍니다 | 실제 현재 시세를 기준으로<br/>시장가 · 지정가 주문을 체결합니다 | 시드머니와 추격 매수 금지 같은 투자 원칙을<br/>먼저 정해 두고 계획대로 투자합니다 |

| 수익률 랭킹 | 투자 복기 |
|:---:|:---:|
| <img width="260" alt="feature-ranking" src="https://github.com/user-attachments/assets/d72c6160-4c3a-4a59-88d3-5304103bbcd7" /> | <img width="260" alt="regret-showcase" src="https://github.com/user-attachments/assets/b8082012-cec9-4217-8470-a6c80669654d" /> |
| 기간별 수익률 순위를 보고<br/>고수의 포트폴리오를 열람합니다 | 원칙을 지켰다면 얼마였을지 실제 자산과 비교하고<br/>어느 거래에서 어떤 원칙을 어겼고 손익이 얼마였는지 보여줍니다 |

---

## 기술 스택

<div align="center">

| 분야 | 기술 |
|:---:|:---|
| **백엔드** | ![Java](https://img.shields.io/badge/Java_21-007396?style=flat-square&logo=openjdk&logoColor=white) ![Spring Boot](https://img.shields.io/badge/Spring_Boot_4.0-6DB33F?style=flat-square&logo=springboot&logoColor=white) ![Spring Data JPA](https://img.shields.io/badge/Spring_Data_JPA-6DB33F?style=flat-square&logo=spring&logoColor=white) ![QueryDSL](https://img.shields.io/badge/QueryDSL-0769AD?style=flat-square) ![RabbitMQ](https://img.shields.io/badge/RabbitMQ-FF6600?style=flat-square&logo=rabbitmq&logoColor=white) |
| **프론트엔드** | ![React](https://img.shields.io/badge/React_19-61DAFB?style=flat-square&logo=react&logoColor=black) ![TypeScript](https://img.shields.io/badge/TypeScript-3178C6?style=flat-square&logo=typescript&logoColor=white) |
| **인프라** | ![Oracle Cloud](https://img.shields.io/badge/Oracle_Cloud-F80000?style=flat-square&logo=oracle&logoColor=white) ![Terraform](https://img.shields.io/badge/Terraform-844FBA?style=flat-square&logo=terraform&logoColor=white) ![Docker](https://img.shields.io/badge/Docker_Compose-2496ED?style=flat-square&logo=docker&logoColor=white) ![Prometheus](https://img.shields.io/badge/Prometheus-E6522C?style=flat-square&logo=prometheus&logoColor=white) ![Grafana](https://img.shields.io/badge/Grafana-F46800?style=flat-square&logo=grafana&logoColor=white) |
| **데이터베이스** | ![MySQL](https://img.shields.io/badge/MySQL-4479A1?style=flat-square&logo=mysql&logoColor=white) ![Redis](https://img.shields.io/badge/Redis-DC382D?style=flat-square&logo=redis&logoColor=white) ![InfluxDB](https://img.shields.io/badge/InfluxDB-22ADF6?style=flat-square&logo=influxdb&logoColor=white) |
| **모바일** | ![Flutter](https://img.shields.io/badge/Flutter-02569B?style=flat-square&logo=flutter&logoColor=white) |
| **AI** | ![Claude Code](https://img.shields.io/badge/Claude_Code-D97757?style=flat-square&logo=claude&logoColor=white) |

</div>

---

## 시스템 아키텍처

<img alt="infra-prod" src="https://github.com/user-attachments/assets/fb2a047d-e911-49e3-a8d8-90ec829c008d" />

| 서비스 | 역할 |
|---|---|
| 모의투자 서버 (`api`) | 사용자 요청을 처리하며 주문 · 잔고 · 송금 · 투자 라운드 · 랭킹 · 복기 등 모의투자 핵심 기능을 담당합니다 |
| 시세 수집기 (`collector`) | 3개 거래소 시세를 정규화해 현재가는 Redis 에 캐싱하고 시세 이력은 InfluxDB 에 저장하며 실시간 시세를 RabbitMQ 로 모의투자 서버와 매칭 엔진에 전달합니다 |
| 매칭 엔진 (`engine`) | 빠른 매칭을 위해 오더북을 메모리에 두고 들어온 주문과 시세를 단일 스레드에서 순서대로 체결합니다 |

---

## 핵심 성과

### 사용자 손익을 지키는 저지연 매칭 엔진 설계 (체결 통보 p99 626초 → 40.3ms)

| 개선 전 · 컨슈머 하나로 처리 | 개선 후 · 인메모리 매칭 엔진 |
|:---:|:---:|
| <img width="400" alt="latency-before" src="https://github.com/user-attachments/assets/6ce50de9-d9e1-4b3b-92af-45518f4de5ba" /><br/>주문이 쌓여 체결이 10분 넘게 지연됨 | <img width="400" alt="latency-after" src="https://github.com/user-attachments/assets/c4713d7f-9234-408b-a566-b04d2c11d36a" /><br/>체결 통보 p99 40.3ms 에서 유지 |
| <img width="400" alt="queue-before" src="https://github.com/user-attachments/assets/6dbf1084-561f-483a-a241-8a8c4ce93d2f" /><br/>대기 메시지가 3만 건 넘게 쌓임 | <img width="400" alt="queue-after" src="https://github.com/user-attachments/assets/c03e909d-9a01-43fc-8076-283ad2e320ff" /><br/>초당 391건이 들어와도 대기 3건 이하 |

#### 문제

체결이 늦을수록 사용자가 대응할 수 없는 무방비 구간이 길어지고 그동안 두 가지 손해가 생깁니다.

- 주문이 누락된 줄 알고 다시 주문해 의도하지 않은 포지션을 잡습니다.
- 체결을 확인하지 못해 손절 · 익절을 걸지 못한 채 급격한 가격 변동을 맞습니다.

피크 타임 시뮬레이션(시세 241건/s · 주문 150건/s)에서 체결 통보 p99 가 626초까지 늘었습니다.
체결 순서를 지키기 위해 컨슈머 하나로 처리하던 구조가 시세 유입 속도를 따라가지 못했기 때문입니다.

#### 해결

사용자가 체결을 즉각적으로 느끼도록 50ms 이내 체결 통보를 목표로 잡고 매칭 엔진을 별도 프로세스로 분리했습니다.

- 오더북 조회부터 매칭까지 디스크나 네트워크를 거치지 않고 메모리에서 끝냅니다.
- 매칭은 단일 스레드가 전담해 시세가 들어온 순서대로 체결하므로 평균 매수가가 어긋나지 않습니다.

#### 결과

정상 부하(20분 유지)와 스파이크(10초 만에 최대치 도달 후 3분 유지) 두 시나리오 모두 목표를 달성했습니다.

- 체결 통보 p99 40.3ms
- 체결 순서 위반 0건

무방비 구간이 사용자가 알아차릴 수 없는 수준으로 줄어 의도하지 않은 포지션과 늦은 대응으로 인한 손실을 구조적으로 막았습니다.
자세한 설계 과정은 [실시간 거래를 위한 매칭 엔진 설계](https://saree98.tistory.com/22) 에 정리했습니다.

### 신뢰성을 강제하는 AI 하네스 구축으로 리뷰 병목 해소 (주간 리뷰 18시간 36분 → 1시간 24분)

| 지표 | 도입 전 · 전체 코드 직접 검토 | 도입 후 · 하네스 적용 |
|---|:---:|:---:|
| 주간 코드 리뷰 시간 | 18시간 36분 | 1시간 24분 |
| 월간 PR | 11건 | 62건 (5.6배) |

#### 문제

AI 가 만든 코드는 그대로 믿을 수 없었고 세 가지 문제가 반복됐습니다.

- 계층 의존 방향 같은 아키텍처 원칙과 컨벤션을 어겼습니다.
- 도메인 로직이 서비스 계층에 흩어졌습니다.
- 완료라고 보고했지만 실제로는 동작하지 않았습니다.

매번 전체 코드를 직접 검토하느라 한 주에 18시간 36분을 리뷰에 썼고 기능 개발과 성능 개선이 멈췄습니다.

#### 해결

믿을 수 있는 코드의 조건을 세 가지로 정하고 조건마다 통과할 때까지 반복하게 했습니다.

- 구조적 일관성은 아키텍처 원칙을 ArchUnit · Checkstyle 테스트로 옮겨 구현이 끝날 때마다 실행하고 통과할 때까지 다시 구현합니다.
- 요구사항 충족은 작업을 마칠 때 인수 테스트를 실행해 실제로 동작해야만 완료로 인정합니다.
- 코드 품질은 DDD · 객체지향 · 동시성 · 성능 · 컨벤션 5개 관점 리뷰를 최대 3회 반복합니다.

#### 결과

세 조건을 모두 갖춘 코드가 매번 나와 전체 코드를 직접 검토하지 않아도 되었습니다.

- 주간 리뷰 시간 18시간 36분 → 1시간 24분 (92% 감소)
- 기능당 평균 리뷰 시간 27분

리뷰에서 되찾은 시간을 기획과 설계에 쏟아 한 달 PR 이 11건에서 62건으로 늘었습니다.
자세한 과정은 [코드 품질을 끌어올린 과정](https://saree98.tistory.com/29) 과 [AI 의 탐색 비용을 줄인 과정](https://saree98.tistory.com/14) 에 정리했습니다.
