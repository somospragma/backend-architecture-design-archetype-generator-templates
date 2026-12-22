package ${packageName};

import java.util.Locale;

/**
 * International bank account number (ISO 13616), without spaces and with valid
 * check digits. The length of each country is not checked.
 */
public record Iban(String value) implements AccountId {

    public Iban {
        if (value == null) {
            throw new DomainException("Iban.value is required");
        }
        value = value.replace(" ", "").toUpperCase(Locale.ROOT);
        if (!value.matches("[A-Z]{2}[0-9]{2}[A-Z0-9]{11,30}") || !hasValidCheckDigits(value)) {
            throw new DomainException("Invalid IBAN");
        }
    }

    public String countryCode() {
        return value.substring(0, 2);
    }

    /** ISO 7064 MOD 97-10: letters count as two digits (A is 10, Z is 35). */
    private static boolean hasValidCheckDigits(String iban) {
        String rearranged = iban.substring(4) + iban.substring(0, 4);
        int remainder = 0;
        for (int i = 0; i < rearranged.length(); i++) {
            int digit = Character.digit(rearranged.charAt(i), Character.MAX_RADIX);
            remainder = (remainder * (digit > 9 ? 100 : 10) + digit) % 97;
        }
        return remainder == 1;
    }
}
