package ${packageName};

import java.math.BigDecimal;
import java.util.Currency;

/**
 * An amount in an ISO 4217 currency, with the limits of ISO 20022: not
 * negative, 18 digits at most and only the decimals the currency has.
 */
public record Money(BigDecimal amount, Currency currency) {

    private static final int MAX_DIGITS = 18;

    public Money {
        if (amount == null) {
            throw new DomainException("Money.amount is required");
        }
        if (currency == null) {
            throw new DomainException("Money.currency is required");
        }
        int decimals = currency.getDefaultFractionDigits();
        if (decimals < 0) {
            throw new DomainException(currency.getCurrencyCode() + " is not a currency for payments");
        }
        if (amount.signum() < 0) {
            throw new DomainException("Money.amount cannot be negative");
        }
        // Checked before setScale: amounts such as 1E999999999 would exhaust the memory there
        BigDecimal significant = amount.stripTrailingZeros();
        if (significant.scale() > decimals) {
            throw new DomainException(currency.getCurrencyCode() + " allows " + decimals + " decimals");
        }
        if ((long) significant.precision() - significant.scale() > MAX_DIGITS - decimals) {
            throw new DomainException("Money.amount allows " + MAX_DIGITS + " digits");
        }
        // Same scale always, so 10 and 10.00 are equal
        amount = significant.setScale(decimals);
    }

    public static Money of(BigDecimal amount, String currencyCode) {
        return new Money(amount, currencyOf(currencyCode));
    }

    public static Money of(String amount, String currencyCode) {
        try {
            return of(new BigDecimal(amount), currencyCode);
        } catch (NumberFormatException e) {
            throw new DomainException("Money.amount is not a number");
        }
    }

    public Money plus(Money other) {
        requireSameCurrency(other);
        return new Money(amount.add(other.amount), currency);
    }

    /** Fails if {@code other} is greater: money is never negative. */
    public Money minus(Money other) {
        requireSameCurrency(other);
        return new Money(amount.subtract(other.amount), currency);
    }

    public boolean isGreaterThan(Money other) {
        requireSameCurrency(other);
        return amount.compareTo(other.amount) > 0;
    }

    private void requireSameCurrency(Money other) {
        if (!currency.equals(other.currency)) {
            throw new DomainException("Cannot operate " + currency.getCurrencyCode()
                + " with " + other.currency.getCurrencyCode());
        }
    }

    private static Currency currencyOf(String code) {
        if (code == null) {
            throw new DomainException("Money.currency is required");
        }
        try {
            return Currency.getInstance(code);
        } catch (IllegalArgumentException e) {
            throw new DomainException("Not an ISO 4217 currency: " + code);
        }
    }
}
