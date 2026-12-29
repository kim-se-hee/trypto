package ksh.tryptobackend.marketdata.domain.vo;

import java.math.BigDecimal;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Optional;
import java.util.stream.Collectors;

public class TickSizes {

    private final Map<String, BigDecimal> values;

    public TickSizes(Map<String, BigDecimal> values) {
        this.values = Map.copyOf(values);
    }

    public static TickSizes from(List<MarketMetaEntry> entries) {
        return new TickSizes(entries.stream()
                .filter(entry -> entry.tickSize() != null)
                .collect(Collectors.toMap(
                        MarketMetaEntry::base, MarketMetaEntry::tickSize, (first, duplicate) -> first)));
    }

    public Optional<BigDecimal> findBySymbol(String coinSymbol) {
        return Optional.ofNullable(coinSymbol).map(values::get);
    }

    @Override
    public boolean equals(Object o) {
        if (this == o) return true;
        if (o == null || getClass() != o.getClass()) return false;
        TickSizes that = (TickSizes) o;
        return Objects.equals(values, that.values);
    }

    @Override
    public int hashCode() {
        return Objects.hash(values);
    }
}
