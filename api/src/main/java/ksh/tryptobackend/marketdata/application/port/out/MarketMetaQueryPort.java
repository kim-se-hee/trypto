package ksh.tryptobackend.marketdata.application.port.out;

import java.util.List;
import java.util.Map;
import ksh.tryptobackend.marketdata.domain.vo.MarketMetaEntry;
import ksh.tryptobackend.marketdata.domain.vo.TickSizes;

public interface MarketMetaQueryPort {

    Map<String, List<MarketMetaEntry>> findAll();

    TickSizes findTickSizesByExchangeName(String exchangeName);
}
