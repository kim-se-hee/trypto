package ksh.tryptocollector.ingest.binance;

import java.math.BigDecimal;
import java.util.List;
import java.util.Optional;

public record BinanceExchangeInfoResponse(List<Symbol> symbols) {

    public record Symbol(String symbol, String status, List<Filter> filters) {
        private static final String PRICE_FILTER = "PRICE_FILTER";

        public Optional<BigDecimal> findTickSize() {
            if (filters == null) {
                return Optional.empty();
            }
            return filters.stream()
                    .filter(filter -> PRICE_FILTER.equals(filter.filterType()))
                    .map(Filter::tickSize)
                    .filter(tickSize -> tickSize != null && tickSize.signum() > 0)
                    .findFirst();
        }
    }

    public record Filter(String filterType, BigDecimal tickSize) {}
}
