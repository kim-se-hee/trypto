package ksh.tryptocollector.ingest.binance;

import java.math.BigDecimal;
import ksh.tryptocollector.model.Exchange;
import ksh.tryptocollector.model.MarketInfo;

public record BinanceMarket(BinanceTickerResponse ticker, BigDecimal tickSize) {

    public String symbol() {
        return ticker.symbol();
    }

    public MarketInfo toMarketInfo() {
        String quote = Exchange.BINANCE.getQuote();
        String base = ticker.symbol().replace(quote, "");
        return new MarketInfo(base, quote, base + "/" + quote, base, tickSize);
    }
}
