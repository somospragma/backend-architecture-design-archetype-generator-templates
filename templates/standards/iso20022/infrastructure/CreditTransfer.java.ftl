package ${packageName};

import ${modelPackage}.shared.AccountId;
import ${modelPackage}.shared.Bic;
import ${modelPackage}.shared.Money;
import java.time.LocalDate;

/**
 * One transfer of a message, in terms of the domain's value objects. Adapters
 * translate between this and their aggregates.
 *
 * @param endToEndId     reference that travels unchanged from debtor to creditor
 * @param date           execution date (pain.001) or settlement date (pacs.008)
 * @param remittanceInfo what the payment is for; may be null
 */
public record CreditTransfer(
    String endToEndId, Money amount, Party debtor, Party creditor, LocalDate date, String remittanceInfo) {

    private static final int MAX_REFERENCE = 35;
    private static final int MAX_TEXT = 140;

    public CreditTransfer {
        requireText("endToEndId", endToEndId, MAX_REFERENCE);
        require("amount", amount);
        require("debtor", debtor);
        require("creditor", creditor);
        require("date", date);
        if (amount.amount().signum() == 0) {
            throw new InvalidIso20022MessageException("amount must be greater than zero");
        }
        if (remittanceInfo != null) {
            requireText("remittanceInfo", remittanceInfo, MAX_TEXT);
        }
    }

    /** Who pays or gets paid: name, account and bank. */
    public record Party(String name, AccountId account, Bic bank) {

        public Party {
            requireText("name", name, MAX_TEXT);
            require("account", account);
            require("bank", bank);
        }
    }

    static void require(String field, Object value) {
        if (value == null) {
            throw new InvalidIso20022MessageException(field + " is required");
        }
    }

    static void requireText(String field, String value, int maxLength) {
        if (value == null || value.isBlank()) {
            throw new InvalidIso20022MessageException(field + " is required");
        }
        if (value.length() > maxLength) {
            throw new InvalidIso20022MessageException(field + " allows " + maxLength + " characters");
        }
    }
}
