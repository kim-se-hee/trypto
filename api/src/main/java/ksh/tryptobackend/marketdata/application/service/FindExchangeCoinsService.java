package ksh.tryptobackend.marketdata.application.service;

import java.util.List;
import ksh.tryptobackend.common.exception.CustomException;
import ksh.tryptobackend.common.exception.ErrorCode;
import ksh.tryptobackend.marketdata.application.port.in.FindExchangeCoinsUseCase;
import ksh.tryptobackend.marketdata.application.port.in.dto.result.ExchangeCoinListResult;
import ksh.tryptobackend.marketdata.application.port.out.CoinQueryPort;
import ksh.tryptobackend.marketdata.application.port.out.ExchangeCoinQueryPort;
import ksh.tryptobackend.marketdata.application.port.out.ExchangeQueryPort;
import ksh.tryptobackend.marketdata.application.port.out.MarketMetaQueryPort;
import ksh.tryptobackend.marketdata.application.port.out.TickerSnapshotQueryPort;
import ksh.tryptobackend.marketdata.domain.model.Exchange;
import ksh.tryptobackend.marketdata.domain.model.ExchangeCoins;
import ksh.tryptobackend.marketdata.domain.vo.CoinSymbols;
import ksh.tryptobackend.marketdata.domain.vo.TickSizes;
import ksh.tryptobackend.marketdata.domain.vo.TickerSnapshots;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
@RequiredArgsConstructor
public class FindExchangeCoinsService implements FindExchangeCoinsUseCase {

    private final ExchangeQueryPort exchangeQueryPort;
    private final ExchangeCoinQueryPort exchangeCoinQueryPort;
    private final CoinQueryPort coinQueryPort;
    private final TickerSnapshotQueryPort tickerSnapshotQueryPort;
    private final MarketMetaQueryPort marketMetaQueryPort;

    @Override
    @Transactional(readOnly = true)
    public List<ExchangeCoinListResult> findByExchangeId(Long exchangeId) {
        Exchange exchange = exchangeQueryPort
                .findExchangeDetailById(exchangeId)
                .orElseThrow(() -> new CustomException(ErrorCode.EXCHANGE_NOT_FOUND));
        ExchangeCoins exchangeCoins =
                exchangeCoinQueryPort.findByExchangeId(exchangeId).onlyTrading();
        CoinSymbols coinSymbols = coinQueryPort.findSymbolsByIds(exchangeCoins.coinIds());
        TickerSnapshots tickerSnapshots =
                tickerSnapshotQueryPort.findByExchangeCoinIds(exchangeCoins.exchangeCoinIds());
        TickSizes tickSizes = marketMetaQueryPort.findTickSizesByExchangeName(exchange.getName());
        return exchangeCoins.values().stream()
                .map(exchangeCoin -> {
                    String coinSymbol = coinSymbols.getSymbol(exchangeCoin.coinId());
                    return ExchangeCoinListResult.of(
                            exchangeCoin,
                            coinSymbol,
                            tickerSnapshots.getSnapshot(exchangeCoin.exchangeCoinId()),
                            tickSizes.findBySymbol(coinSymbol).orElse(null));
                })
                .toList();
    }
}
