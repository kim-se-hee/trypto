package ksh.tryptocollector.ingest.binance;

import static org.assertj.core.api.Assertions.assertThat;

import java.math.BigDecimal;
import java.util.List;
import ksh.tryptocollector.model.MarketInfo;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;
import tools.jackson.databind.ObjectMapper;
import tools.jackson.databind.json.JsonMapper;

class BinanceMarketTest {

    private final ObjectMapper objectMapper = JsonMapper.builder().build();

    @Test
    @DisplayName("바이낸스 코인의 PRICE_FILTER tickSize 가 저장용 JSON 의 tickSize 로 이어진다")
    void toMarketInfo_priceFilterPresent_keepsTickSize() {
        BinanceExchangeInfoResponse.Symbol symbol = symbolWithFilters("""
                [
                  {"filterType": "LOT_SIZE", "minQty": "1.00", "stepSize": "1.00"},
                  {"filterType": "PRICE_FILTER", "minPrice": "0.00000001", "tickSize": "0.00000001"}
                ]""");

        MarketInfo info = marketOf(symbol).toMarketInfo();

        assertThat(info).isEqualTo(new MarketInfo("PEPE", "USDT", "PEPE/USDT", "PEPE", new BigDecimal("0.00000001")));
        assertThat(objectMapper
                        .readTree(objectMapper.writeValueAsString(List.of(info)))
                        .get(0)
                        .get("tickSize")
                        .decimalValue())
                .isEqualByComparingTo("0.00000001");
    }

    @ParameterizedTest
    @ValueSource(
            strings = {
                "null",
                "[]",
                "[{\"filterType\": \"LOT_SIZE\", \"stepSize\": \"1.00\"}]",
                "[{\"filterType\": \"PRICE_FILTER\", \"tickSize\": \"0.00000000\"}]"
            })
    @DisplayName("가격 단위를 알 수 없으면 tickSize 를 비우고 JSON 에도 싣지 않는다")
    void toMarketInfo_tickSizeUnknown_omitsTickSize(String filters) {
        MarketInfo info = marketOf(symbolWithFilters(filters)).toMarketInfo();

        assertThat(info.tickSize()).isNull();
        assertThat(objectMapper.writeValueAsString(info)).doesNotContain("tickSize");
    }

    private BinanceExchangeInfoResponse.Symbol symbolWithFilters(String filters) {
        String json = """
                {"symbols": [{"symbol": "PEPEUSDT", "status": "TRADING", "baseAsset": "PEPE", "filters": %s}]}
                """.formatted(filters);
        return objectMapper
                .readValue(json, BinanceExchangeInfoResponse.class)
                .symbols()
                .getFirst();
    }

    private BinanceMarket marketOf(BinanceExchangeInfoResponse.Symbol symbol) {
        BinanceTickerResponse ticker = new BinanceTickerResponse(symbol.symbol(), "0.00001234", "1.230", "1000");
        return new BinanceMarket(ticker, symbol.findTickSize().orElse(null));
    }
}
