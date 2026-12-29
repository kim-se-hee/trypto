package ksh.tryptobackend.marketdata.domain.vo;

import java.math.BigDecimal;

public record MarketMetaEntry(String base, String quote, String displayName, BigDecimal tickSize) {}
