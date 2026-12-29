package ksh.tryptobackend.marketdata.adapter.out;

import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import ksh.tryptobackend.marketdata.application.port.out.MarketMetaQueryPort;
import ksh.tryptobackend.marketdata.domain.vo.MarketMetaEntry;
import ksh.tryptobackend.marketdata.domain.vo.TickSizes;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.stereotype.Component;
import tools.jackson.core.type.TypeReference;
import tools.jackson.databind.ObjectMapper;

@Slf4j
@Component
@RequiredArgsConstructor
public class MarketMetaQueryAdapter implements MarketMetaQueryPort {

    private static final String KEY_PREFIX = "market-meta:";

    private final StringRedisTemplate redisTemplate;
    private final ObjectMapper objectMapper;

    @Override
    public Map<String, List<MarketMetaEntry>> findAll() {
        Set<String> keys = redisTemplate.keys(KEY_PREFIX + "*");
        if (keys == null || keys.isEmpty()) {
            log.warn("Redis에 market-meta 키가 없습니다");
            return Map.of();
        }

        Map<String, List<MarketMetaEntry>> result = new HashMap<>();
        for (String key : keys) {
            String exchangeName = key.substring(KEY_PREFIX.length());
            String json = redisTemplate.opsForValue().get(key);
            if (json == null) {
                continue;
            }

            parseEntries(exchangeName, json).ifPresent(entries -> {
                result.put(exchangeName, entries);
                log.info("market-meta:{} 로드 완료: {}건", exchangeName, entries.size());
            });
        }
        return result;
    }

    @Override
    public TickSizes findTickSizesByExchangeName(String exchangeName) {
        return Optional.ofNullable(redisTemplate.opsForValue().get(KEY_PREFIX + exchangeName))
                .flatMap(json -> parseEntries(exchangeName, json))
                .map(TickSizes::from)
                .orElseGet(() -> new TickSizes(Map.of()));
    }

    private Optional<List<MarketMetaEntry>> parseEntries(String exchangeName, String json) {
        try {
            return Optional.of(objectMapper.readValue(json, new TypeReference<List<MarketMetaEntry>>() {}));
        } catch (Exception e) {
            log.error("market-meta:{} 파싱 실패", exchangeName, e);
            return Optional.empty();
        }
    }
}
