import 'package:decimal/decimal.dart';

import '../../core/constants/exchanges.dart';
import '../../core/json/decimal_x.dart';
import '../../models/round.dart';

/// 서버가 잔고를 소수 8자리까지 관리한다.
const int _quantityScale = 8;

/// 출금을 받을 지갑.
class WithdrawDestination {
  const WithdrawDestination({
    required this.walletId,
    required this.name,
    required this.isListed,
  });

  final int walletId;
  final String name;

  /// 이 코인을 취급하지 않는 거래소로는 보낼 수 없다.
  final bool isListed;
}

/// 이 라운드의 다른 거래소 지갑. 코인을 취급하지 않는 곳도 왜 보낼 수 없는지 보이게 남긴다.
/// 상장 목록을 아직 모르는 거래소는 막지 않는다. 미상장이면 서버가 거절한다.
List<WithdrawDestination> withdrawDestinations({
  required ActiveRound round,
  required int fromWalletId,
  required int coinId,
  required Map<int, Set<int>> listedCoinIds,
}) => [
  for (final wallet in round.wallets)
    if (wallet.walletId != fromWalletId)
      if (ExchangeIds.byId(wallet.exchangeId) case final exchange?)
        WithdrawDestination(
          walletId: wallet.walletId,
          name: exchange.name,
          isListed: listedCoinIds[exchange.id]?.contains(coinId) ?? true,
        ),
];

/// 입력칸의 글자를 수량으로 바꾼다. 쉼표를 받아 주고 소수 8자리 아래는 버린다. 읽을 수 없으면 0.
Decimal parseWithdrawAmount(String text) {
  final amount = Decimal.tryParse(text.replaceAll(',', '').trim());
  if (amount == null || amount < Decimal.zero) return Decimal.zero;
  return amount.floor(scale: _quantityScale);
}

/// 보낼 수 없는 수량이면 그 까닭.
String? validateWithdrawAmount(Decimal amount, double available) {
  if (amount <= Decimal.zero) return '수량을 입력해 주세요.';
  if (amount > available.dec) return '출금 가능 수량보다 많습니다.';
  return null;
}
