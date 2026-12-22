package ${packageName};

import ${infrastructurePackage}.iso20022.CreditTransfer;
import ${infrastructurePackage}.iso20022.CreditTransfer.Party;
import ${infrastructurePackage}.iso20022.CreditTransferMessage;
import ${infrastructurePackage}.iso20022.CustomerCreditTransferMapper;
import ${infrastructurePackage}.iso20022.InterbankCreditTransferMapper;
import ${infrastructurePackage}.iso20022.InvalidIso20022MessageException;
import ${modelPackage}.shared.Bic;
import ${modelPackage}.shared.DomesticAccount;
import ${modelPackage}.shared.Iban;
import ${modelPackage}.shared.Money;
import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.util.List;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.CsvSource;
import org.junit.jupiter.params.provider.NullAndEmptySource;
import org.junit.jupiter.params.provider.ValueSource;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

class CreditTransferMappersTest {

    private static final LocalDate TODAY = LocalDate.of(2026, 12, 22);
    private static final Party ANA = new Party("Ana", new DomesticAccount("03112345678"), new Bic("COLOCOBM"));
    private static final Party HANS = new Party("Hans", new Iban("DE89370400440532013000"), new Bic("DEUTDEFF"));

    private static final CreditTransferMessage MESSAGE = new CreditTransferMessage(
        "MSG-1", OffsetDateTime.parse("2026-12-22T10:15:30.123456-05:00"), List.of(
            new CreditTransfer("E2E-1", Money.of("1500000.50", "COP"), ANA, HANS, TODAY, "Invoice 1 & 2"),
            new CreditTransfer("E2E-2", Money.of("20", "EUR"), ANA, HANS, TODAY, null),
            new CreditTransfer("E2E-3", Money.of("30", "EUR"), HANS, ANA, TODAY.plusDays(1), "Refund")));

    private final InterbankCreditTransferMapper interbank = new InterbankCreditTransferMapper();
    private final CustomerCreditTransferMapper customer = new CustomerCreditTransferMapper();

    @Test
    void interbankMessageKeepsEveryTransfer() {
        String xml = interbank.toXml(MESSAGE);

        assertThat(xml).contains("urn:iso:std:iso:20022:tech:xsd:pacs.008.001.08", "Ccy=\"COP\">1500000.50<");
        assertThat(interbank.fromXml(xml)).isEqualTo(MESSAGE);
    }

    @Test
    void customerMessageGroupsTransfersByDebtorAndDate() {
        String xml = customer.toXml(MESSAGE);

        assertThat(xml).contains("urn:iso:std:iso:20022:tech:xsd:pain.001.001.09");
        assertThat(xml.split("PmtInfId>")).hasSize(5); // opened and closed twice
        assertThat(customer.fromXml(xml)).isEqualTo(MESSAGE);
    }

    @Test
    void readsAMomentAsItsDay() {
        String xml = customer.toXml(MESSAGE)
            .replaceAll("(<[a-z]*:?)Dt>2026-12-22<(/[a-z]*:?)Dt>", "$1DtTm>2026-12-22T08:00:00-05:00<$2DtTm>");

        assertThat(xml).contains("DtTm>2026-12-22T08:00:00-05:00");
        assertThat(customer.fromXml(xml)).isEqualTo(MESSAGE);
    }

    @Test
    void readsTheSettlementDateOfTheGroup() {
        String xml = interbank.toXml(new CreditTransferMessage(
                MESSAGE.messageId(), MESSAGE.createdAt(), MESSAGE.transfers().subList(0, 1)))
            .replaceAll("\\s*<[a-z]*:?IntrBkSttlmDt>[^<]*</[a-z]*:?IntrBkSttlmDt>", "")
            .replaceFirst("(<([a-z]*:?)SttlmInf>)", "<$2IntrBkSttlmDt>2026-12-22</$2IntrBkSttlmDt>$1");

        assertThat(interbank.fromXml(xml).transfers()).singleElement()
            .extracting(CreditTransfer::date).isEqualTo(TODAY);
    }

    @ParameterizedTest
    @NullAndEmptySource
    @ValueSource(strings = {"not xml", "<Document/>"})
    void rejectsWhatIsNotAMessage(String xml) {
        assertThatThrownBy(() -> interbank.fromXml(xml)).isInstanceOf(InvalidIso20022MessageException.class);
        assertThatThrownBy(() -> customer.fromXml(xml)).isInstanceOf(InvalidIso20022MessageException.class);
    }

    @Test
    void rejectsAnotherTypeOfMessage() {
        String pain = customer.toXml(MESSAGE);
        String pacs = interbank.toXml(MESSAGE);

        assertThatThrownBy(() -> interbank.fromXml(pain)).isInstanceOf(InvalidIso20022MessageException.class);
        assertThatThrownBy(() -> customer.fromXml(pacs)).isInstanceOf(InvalidIso20022MessageException.class);
    }

    @Test
    void rejectsExternalEntities() {
        String xml = interbank.toXml(MESSAGE).replaceFirst("<\\?xml[^>]*>",
            "<!DOCTYPE d [<!ENTITY secret SYSTEM \"file:///etc/passwd\">]>").replace("MSG-1", "&secret;");

        assertThatThrownBy(() -> interbank.fromXml(xml)).isInstanceOf(InvalidIso20022MessageException.class);
    }

    @ParameterizedTest
    @CsvSource({"DE89370400440532013000, DE00370400440532013000, IBAN", "DEUTDEFF, DEUT, BIC",
        "Ccy=\"COP\", Ccy=\"ABC\", ISO 4217", "1500000.50, 1500000.505, decimals", ">E2E-1<, > <, endToEndId",
        ">Ana<, ><, name"})
    void saysWhatIsWrongInAMessage(String valid, String invalid, String error) {
        String xml = interbank.toXml(MESSAGE).replace(valid, invalid);

        assertThatThrownBy(() -> interbank.fromXml(xml))
            .isInstanceOf(InvalidIso20022MessageException.class).hasMessageContaining(error);
    }

    @Test
    void rejectsTransfersThatDoNotFitInAMessage() {
        Money amount = Money.of("1", "COP");
        Money zero = Money.of("0", "COP");
        String longText = "x".repeat(141);
        OffsetDateTime now = MESSAGE.createdAt();
        List<CreditTransfer> none = List.of();

        assertThatThrownBy(() -> new CreditTransfer("E2E", zero, ANA, HANS, TODAY, null))
            .isInstanceOf(InvalidIso20022MessageException.class).hasMessageContaining("amount");
        assertThatThrownBy(() -> new CreditTransfer("E2E", amount, ANA, HANS, TODAY, longText))
            .isInstanceOf(InvalidIso20022MessageException.class).hasMessageContaining("remittanceInfo");
        assertThatThrownBy(() -> new CreditTransfer("E2E", amount, ANA, null, TODAY, null))
            .isInstanceOf(InvalidIso20022MessageException.class).hasMessageContaining("creditor");
        assertThatThrownBy(() -> new CreditTransferMessage("MSG", now, none))
            .isInstanceOf(InvalidIso20022MessageException.class).hasMessageContaining("transfer");
    }
}
