package ksh.tryptobackend.acceptance.steps.wallet;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.tuple;

import io.cucumber.java.en.Given;
import io.cucumber.java.en.Then;
import io.cucumber.java.en.When;
import java.math.BigDecimal;
import java.time.LocalDateTime;
import java.util.List;
import java.util.Map;
import ksh.tryptobackend.acceptance.testclient.CommonApiClient;
import ksh.tryptobackend.wallet.adapter.out.persistence.entity.TransferJpaEntity;
import ksh.tryptobackend.wallet.adapter.out.persistence.repository.TransferJpaRepository;
import ksh.tryptobackend.wallet.domain.model.Transfer;
import ksh.tryptobackend.wallet.domain.vo.TransferStatus;
import org.springframework.jdbc.core.JdbcTemplate;

public class TransferHistoryStepDefinition {

    private static final Long USER_ID = 1L;
    private static final Long OTHER_USER_ID = 2L;
    private static final Long WALLET_ID = 100L;
    private static final Long RECEIVER_WALLET_ID = 200L;
    private static final Long SENDER_WALLET_ID = 300L;
    private static final Long COIN_ID = 2L;
    private static final String COIN_SYMBOL = "BTC";
    private static final Long EXCHANGE_ID = 1L;

    private final CommonApiClient apiClient;
    private final TransferJpaRepository transferJpaRepository;
    private final JdbcTemplate jdbcTemplate;

    private Long walletId;

    public TransferHistoryStepDefinition(
            CommonApiClient apiClient, TransferJpaRepository transferJpaRepository, JdbcTemplate jdbcTemplate) {
        this.apiClient = apiClient;
        this.transferJpaRepository = transferJpaRepository;
        this.jdbcTemplate = jdbcTemplate;
    }

    @Given("송금 내역 조회용 지갑과 송금 데이터가 준비되어 있다")
    public void 송금_내역_조회용_지갑과_송금_데이터가_준비되어_있다() {
        createWalletWithOwner(WALLET_ID, USER_ID);
        createWalletWithOwner(RECEIVER_WALLET_ID, OTHER_USER_ID);
        createWalletWithOwner(SENDER_WALLET_ID, OTHER_USER_ID);

        LocalDateTime now = LocalDateTime.now();

        // WITHDRAW: WALLET_ID -> RECEIVER_WALLET_ID (SUCCESS)
        LocalDateTime withdrawCreatedAt = now.minusHours(3);
        saveTransfer(Transfer.builder()
                .fromWalletId(WALLET_ID)
                .toWalletId(RECEIVER_WALLET_ID)
                .coinId(COIN_ID)
                .amount(new BigDecimal("0.01"))
                .status(TransferStatus.SUCCESS)
                .createdAt(withdrawCreatedAt)
                .completedAt(withdrawCreatedAt)
                .build());

        // DEPOSIT: SENDER_WALLET_ID -> WALLET_ID (SUCCESS)
        LocalDateTime depositCreatedAt = now.minusHours(2);
        saveTransfer(Transfer.builder()
                .fromWalletId(SENDER_WALLET_ID)
                .toWalletId(WALLET_ID)
                .coinId(COIN_ID)
                .amount(new BigDecimal("0.005"))
                .status(TransferStatus.SUCCESS)
                .createdAt(depositCreatedAt)
                .completedAt(depositCreatedAt)
                .build());

        walletId = WALLET_ID;
    }

    @When("지갑의 송금 내역을 ALL 타입으로 조회한다")
    public void 지갑의_송금_내역을_ALL_타입으로_조회한다() {
        apiClient.loginAs(USER_ID);
        apiClient.get("/api/wallets/" + walletId + "/transfers?type=ALL");
    }

    @When("지갑의 송금 내역을 DEPOSIT 타입으로 조회한다")
    public void 지갑의_송금_내역을_DEPOSIT_타입으로_조회한다() {
        apiClient.loginAs(USER_ID);
        apiClient.get("/api/wallets/" + walletId + "/transfers?type=DEPOSIT");
    }

    @When("지갑의 송금 내역을 WITHDRAW 타입으로 조회한다")
    public void 지갑의_송금_내역을_WITHDRAW_타입으로_조회한다() {
        apiClient.loginAs(USER_ID);
        apiClient.get("/api/wallets/" + walletId + "/transfers?type=WITHDRAW");
    }

    @When("지갑의 송금 내역을 size {int}로 조회한다")
    public void 지갑의_송금_내역을_size로_조회한다(int size) {
        apiClient.loginAs(USER_ID);
        apiClient.get("/api/wallets/" + walletId + "/transfers?size=" + size);
    }

    @When("다른 사용자의 지갑으로 송금 내역을 조회한다")
    public void 다른_사용자의_지갑으로_송금_내역을_조회한다() {
        apiClient.loginAs(OTHER_USER_ID);
        apiClient.get("/api/wallets/" + WALLET_ID + "/transfers");
    }

    @When("존재하지 않는 지갑으로 송금 내역을 조회한다")
    public void 존재하지_않는_지갑으로_송금_내역을_조회한다() {
        apiClient.loginAs(USER_ID);
        apiClient.get("/api/wallets/999999/transfers");
    }

    @Then("송금 내역이 {int}건 조회된다")
    public void 송금_내역이_N건_조회된다(int count) {
        apiClient
                .getLastResponse()
                .expectBody()
                .jsonPath("$.data.content.length()")
                .isEqualTo(count);
    }

    @Then("송금 내역에 DEPOSIT과 WITHDRAW가 모두 포함된다")
    public void 송금_내역에_DEPOSIT과_WITHDRAW가_모두_포함된다() {
        byte[] body = apiClient.getLastResponse().expectBody().returnResult().getResponseBody();
        List<String> types = com.jayway.jsonpath.JsonPath.read(new String(body), "$.data.content[*].type");
        assertThat(types).contains("DEPOSIT", "WITHDRAW");
    }

    @Then("송금 내역의 타입이 모두 {string}이다")
    public void 송금_내역의_타입이_모두_이다(String expectedType) {
        byte[] body = apiClient.getLastResponse().expectBody().returnResult().getResponseBody();
        List<String> types = com.jayway.jsonpath.JsonPath.read(new String(body), "$.data.content[*].type");
        assertThat(types).isNotEmpty().allMatch(type -> type.equals(expectedType));
    }

    @Then("송금 내역에 coinSymbol이 모두 포함된다")
    public void 송금_내역에_coinSymbol이_모두_포함된다() {
        byte[] body = apiClient.getLastResponse().expectBody().returnResult().getResponseBody();
        List<String> symbols = com.jayway.jsonpath.JsonPath.read(new String(body), "$.data.content[*].coinSymbol");
        assertThat(symbols).isNotEmpty().allMatch(symbol -> symbol.equals(COIN_SYMBOL));
    }

    @Then("출금은 받은 지갑이, 입금은 보낸 지갑이 상대 지갑으로 조회된다")
    public void 출금은_받은_지갑이_입금은_보낸_지갑이_상대_지갑으로_조회된다() {
        byte[] body = apiClient.getLastResponse().expectBody().returnResult().getResponseBody();
        List<Map<String, Object>> content = com.jayway.jsonpath.JsonPath.read(new String(body), "$.data.content[*]");
        assertThat(content)
                .extracting(t -> t.get("type"), t -> ((Number) t.get("counterpartWalletId")).longValue())
                .containsExactlyInAnyOrder(tuple("WITHDRAW", RECEIVER_WALLET_ID), tuple("DEPOSIT", SENDER_WALLET_ID));
    }

    @Then("SUCCESS 송금의 completedAt이 createdAt과 동일하다")
    public void SUCCESS_송금의_completedAt이_createdAt과_동일하다() {
        byte[] body = apiClient.getLastResponse().expectBody().returnResult().getResponseBody();
        List<Map<String, Object>> content = com.jayway.jsonpath.JsonPath.read(new String(body), "$.data.content[*]");
        List<Map<String, Object>> successTransfers =
                content.stream().filter(t -> "SUCCESS".equals(t.get("status"))).toList();
        assertThat(successTransfers).isNotEmpty();
        successTransfers.forEach(
                t -> assertThat(t.get("completedAt")).isNotNull().isEqualTo(t.get("createdAt")));
    }

    private void createWalletWithOwner(Long walletIdToCreate, Long userId) {
        Long roundId = walletIdToCreate;
        jdbcTemplate.update(
                "INSERT INTO investment_round (round_id, version, user_id, round_number,"
                        + " initial_seed, emergency_funding_limit, emergency_charge_count, status,"
                        + " started_at) VALUES (?, 0, ?, 1, 10000000, 1000000, 0, 'ACTIVE', ?)",
                roundId,
                userId,
                LocalDateTime.now());
        jdbcTemplate.update(
                "INSERT INTO wallet (wallet_id, round_id, exchange_id, seed_amount, created_at) "
                        + "VALUES (?, ?, ?, 10000000, ?)",
                walletIdToCreate,
                roundId,
                EXCHANGE_ID,
                LocalDateTime.now());
    }

    private void saveTransfer(Transfer transfer) {
        transferJpaRepository.save(TransferJpaEntity.fromDomain(transfer));
    }
}
