package ${packageName};

/**
 * Identifies an account as ISO 20022 does: by its {@link Iban} or, in countries
 * without IBAN (Colombia or the United States, among others), by the number the
 * bank gives it, a {@link DomesticAccount}.
 */
public sealed interface AccountId permits Iban, DomesticAccount {

    String value();
}
