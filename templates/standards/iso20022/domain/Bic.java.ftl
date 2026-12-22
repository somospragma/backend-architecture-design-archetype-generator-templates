package ${packageName};

import java.util.Locale;

/** Business identifier code of a bank (ISO 9362): 8 characters, or 11 with the branch. */
public record Bic(String value) {

    public Bic {
        if (value == null) {
            throw new DomainException("Bic.value is required");
        }
        value = value.strip().toUpperCase(Locale.ROOT);
        if (!value.matches("[A-Z0-9]{4}[A-Z]{2}[A-Z0-9]{2}([A-Z0-9]{3})?")) {
            throw new DomainException("Invalid BIC");
        }
    }

    public String countryCode() {
        return value.substring(4, 6);
    }
}
