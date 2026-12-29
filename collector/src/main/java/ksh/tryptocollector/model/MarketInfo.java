package ksh.tryptocollector.model;

import com.fasterxml.jackson.annotation.JsonInclude;
import java.math.BigDecimal;

@JsonInclude(JsonInclude.Include.NON_NULL)
public record MarketInfo(String base, String quote, String pair, String displayName, BigDecimal tickSize) {

    public MarketInfo(String base, String quote, String pair, String displayName) {
        this(base, quote, pair, displayName, null);
    }
}
