package ${packageName};

import ${modelPackage}.shared.Bic;
import ${modelPackage}.shared.DomainException;
import ${modelPackage}.shared.DomesticAccount;
import ${modelPackage}.shared.Iban;
import ${modelPackage}.shared.Money;
import java.math.BigDecimal;
import java.util.Currency;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.CsvSource;
import org.junit.jupiter.params.provider.NullAndEmptySource;
import org.junit.jupiter.params.provider.ValueSource;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

class Iso20022ValueObjectsTest {

    @ParameterizedTest
    @CsvSource({"10, COP, 10.00", "10.5, USD, 10.50", "10.000, JPY, 10", "1.234, KWD, 1.234", "0, EUR, 0.00",
        "9999999999999999.99, COP, 9999999999999999.99"})
    void moneyHasTheDecimalsOfItsCurrency(String amount, String currency, String expected) {
        assertThat(Money.of(amount, currency).amount()).isEqualTo(new BigDecimal(expected));
    }

    @ParameterizedTest
    @CsvSource({"-1, COP", "1.001, COP", "1.5, JPY", "10000000000000000, COP", "1E999999999, COP",
        "1E-999999999, COP", "abc, COP", "1, ABC", "1, cop", "1, XXX", "1,"})
    void moneyRejectsWhatThePaymentCannotCarry(String amount, String currency) {
        assertThatThrownBy(() -> Money.of(amount, currency)).isInstanceOf(DomainException.class);
    }

    @Test
    void moneyRequiresAmountAndCurrency() {
        Currency pesos = Currency.getInstance("COP");
        assertThatThrownBy(() -> new Money(null, pesos)).isInstanceOf(DomainException.class);
        assertThatThrownBy(() -> new Money(BigDecimal.ONE, null)).isInstanceOf(DomainException.class);
    }

    @Test
    void moneyOperatesInTheSameCurrency() {
        Money ten = Money.of("10", "COP");
        Money four = Money.of("4.00", "COP");
        Money dollars = Money.of("1", "USD");

        assertThat(ten.plus(four)).isEqualTo(Money.of("14", "COP"));
        assertThat(ten.minus(four)).isEqualTo(Money.of("6", "COP"));
        assertThat(ten.isGreaterThan(four)).isTrue();
        assertThat(four.isGreaterThan(ten)).isFalse();
        assertThatThrownBy(() -> four.minus(ten)).isInstanceOf(DomainException.class);
        assertThatThrownBy(() -> ten.plus(dollars)).isInstanceOf(DomainException.class).hasMessageContaining("USD");
    }

    @ParameterizedTest
    @ValueSource(strings = {"DE89370400440532013000", "GB82 WEST 1234 5698 7654 32", "es9121000418450200051332"})
    void ibanAcceptsValidCheckDigits(String value) {
        Iban iban = new Iban(value);
        assertThat(iban.value()).doesNotContain(" ").isUpperCase().startsWith(iban.countryCode());
    }

    @ParameterizedTest
    @NullAndEmptySource
    @ValueSource(strings = {"DE88370400440532013000", "DE89", "8937040044053201300", "DE89-3704-0044-0532-0130-00"})
    void ibanRejectsTheRest(String value) {
        assertThatThrownBy(() -> new Iban(value)).isInstanceOf(DomainException.class);
    }

    @ParameterizedTest
    @ValueSource(strings = {"COLOCOBM", "deutdeffxxx"})
    void bicHasEightOrElevenCharacters(String value) {
        Bic bic = new Bic(value);
        assertThat(bic.value()).isUpperCase();
        assertThat(bic.countryCode()).isEqualTo(bic.value().substring(4, 6));
    }

    @ParameterizedTest
    @NullAndEmptySource
    @ValueSource(strings = {"COLOCOB", "COLO1OBM", "COLOCOBMXX"})
    void bicRejectsTheRest(String value) {
        assertThatThrownBy(() -> new Bic(value)).isInstanceOf(DomainException.class);
    }

    @ParameterizedTest
    @NullAndEmptySource
    @ValueSource(strings = {" ", "12345678901234567890123456789012345"})
    void domesticAccountHasUpTo34Characters(String value) {
        assertThat(new DomesticAccount(" 031-123456-78 ").value()).isEqualTo("031-123456-78");
        assertThatThrownBy(() -> new DomesticAccount(value)).isInstanceOf(DomainException.class);
    }
}
