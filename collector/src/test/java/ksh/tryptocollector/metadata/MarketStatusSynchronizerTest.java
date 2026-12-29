package ksh.tryptocollector.metadata;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.BDDMockito.given;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;

import java.math.BigDecimal;
import java.util.List;
import ksh.tryptocollector.distribute.rabbitmq.MarketStatusPublisher;
import ksh.tryptocollector.ha.LeaderElection;
import ksh.tryptocollector.ingest.binance.BinanceMarket;
import ksh.tryptocollector.ingest.binance.BinanceRestClient;
import ksh.tryptocollector.ingest.binance.BinanceTickerResponse;
import ksh.tryptocollector.ingest.bithumb.BithumbRestClient;
import ksh.tryptocollector.ingest.upbit.UpbitRestClient;
import ksh.tryptocollector.model.Exchange;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

@ExtendWith(MockitoExtension.class)
class MarketStatusSynchronizerTest {

    private static final BinanceMarket BTC = market("BTCUSDT", "0.01000000");
    private static final BinanceMarket BTC_FINER_TICK = market("BTCUSDT", "0.00100000");
    private static final BinanceMarket ETH = market("ETHUSDT", "0.01000000");

    @Mock
    private LeaderElection leaderElection;

    @Mock
    private MarketMetadataRedisRepository marketMetadataRedisRepository;

    @Mock
    private MarketStatusPublisher marketStatusPublisher;

    @Mock
    private UpbitRestClient upbitRestClient;

    @Mock
    private BithumbRestClient bithumbRestClient;

    @Mock
    private BinanceRestClient binanceRestClient;

    private final MarketInfoCache marketInfoCache = new MarketInfoCache();
    private MarketStatusSynchronizer synchronizer;

    @BeforeEach
    void setUp() {
        given(leaderElection.isLeader()).willReturn(true);
        synchronizer = new MarketStatusSynchronizer(
                leaderElection,
                marketInfoCache,
                marketMetadataRedisRepository,
                marketStatusPublisher,
                upbitRestClient,
                bithumbRestClient,
                binanceRestClient);
        marketInfoCache.put(Exchange.BINANCE, BTC.symbol(), BTC.toMarketInfo());
        marketInfoCache.put(Exchange.BINANCE, ETH.symbol(), ETH.toMarketInfo());
    }

    @Test
    @DisplayName("상장 코인은 그대로인데 가격 단위만 바뀌면 새 값으로 저장하고, 상장 상태 이벤트는 발행하지 않는다")
    void sync_tickSizeChanged_savesLatestWithoutStatusEvent() {
        given(binanceRestClient.fetchTradingUsdtMarkets())
                .willReturn(List.of(BTC, ETH))
                .willReturn(List.of(BTC_FINER_TICK, ETH));

        synchronizer.sync();
        synchronizer.sync();

        verify(marketMetadataRedisRepository)
                .save(eq(Exchange.BINANCE), eq(marketInfoCache.getMarketInfos(Exchange.BINANCE)));
        assertThat(marketInfoCache.getMarketInfos(Exchange.BINANCE))
                .containsExactlyInAnyOrder(BTC_FINER_TICK.toMarketInfo(), ETH.toMarketInfo());
        verify(marketStatusPublisher, never()).publish(any());
    }

    @Test
    @DisplayName("상장 코인과 가격 단위가 모두 그대로면 다시 저장하지 않는다")
    void sync_nothingChanged_doesNotSave() {
        given(binanceRestClient.fetchTradingUsdtMarkets()).willReturn(List.of(BTC, ETH));

        synchronizer.sync();
        synchronizer.sync();

        verify(marketMetadataRedisRepository, never()).save(any(), any());
    }

    @Test
    @DisplayName("초기 적재가 끝나지 않아 아직 모르는 코인은 가격 단위 비교에서 건너뛴다")
    void sync_marketNotLoadedYet_skipsRefresh() {
        BinanceMarket notLoaded = market("XRPUSDT", "0.00010000");
        given(binanceRestClient.fetchTradingUsdtMarkets()).willReturn(List.of(BTC, ETH, notLoaded));

        synchronizer.sync();
        synchronizer.sync();

        assertThat(marketInfoCache.find(Exchange.BINANCE, notLoaded.symbol())).isEmpty();
        verify(marketMetadataRedisRepository, never()).save(any(), any());
    }

    private static BinanceMarket market(String symbol, String tickSize) {
        return new BinanceMarket(new BinanceTickerResponse(symbol, "100.0", "1.0", "1000.0"), new BigDecimal(tickSize));
    }
}
