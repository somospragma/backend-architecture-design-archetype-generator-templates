package ${packageName};

/** Account number of a country without IBAN, as the bank gives it. */
public record DomesticAccount(String value) implements AccountId {

    private static final int MAX_LENGTH = 34;

    public DomesticAccount {
        if (value == null || value.isBlank()) {
            throw new DomainException("DomesticAccount.value is required");
        }
        value = value.strip();
        if (value.length() > MAX_LENGTH) {
            throw new DomainException("DomesticAccount.value allows " + MAX_LENGTH + " characters");
        }
    }
}
