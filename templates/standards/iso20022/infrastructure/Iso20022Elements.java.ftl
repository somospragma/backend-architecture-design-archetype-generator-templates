package ${packageName};

import com.prowidesoftware.swift.model.mx.dic.AccountIdentification4Choice;
import com.prowidesoftware.swift.model.mx.dic.BranchAndFinancialInstitutionIdentification6;
import com.prowidesoftware.swift.model.mx.dic.CashAccount38;
import com.prowidesoftware.swift.model.mx.dic.FinancialInstitutionIdentification18;
import com.prowidesoftware.swift.model.mx.dic.GenericAccountIdentification1;
import com.prowidesoftware.swift.model.mx.dic.PartyIdentification135;
import com.prowidesoftware.swift.model.mx.dic.RemittanceInformation16;
import ${modelPackage}.shared.AccountId;
import ${modelPackage}.shared.Bic;
import ${modelPackage}.shared.DomainException;
import ${modelPackage}.shared.DomesticAccount;
import ${modelPackage}.shared.Iban;
import ${packageName}.CreditTransfer.Party;
import java.util.function.Function;
import java.util.function.Supplier;

/** Elements that pain.001 and pacs.008 share. */
final class Iso20022Elements {

    private Iso20022Elements() {
    }

    static PartyIdentification135 party(Party party) {
        return new PartyIdentification135().setNm(party.name());
    }

    static BranchAndFinancialInstitutionIdentification6 agent(Party party) {
        return new BranchAndFinancialInstitutionIdentification6()
            .setFinInstnId(new FinancialInstitutionIdentification18().setBICFI(party.bank().value()));
    }

    static CashAccount38 account(Party party) {
        AccountIdentification4Choice id = new AccountIdentification4Choice();
        if (party.account() instanceof Iban iban) {
            id.setIBAN(iban.value());
        } else {
            id.setOthr(new GenericAccountIdentification1().setId(party.account().value()));
        }
        return new CashAccount38().setId(id);
    }

    static RemittanceInformation16 remittance(CreditTransfer transfer) {
        return transfer.remittanceInfo() == null
            ? null : new RemittanceInformation16().addUstrd(transfer.remittanceInfo());
    }

    static Party party(
            PartyIdentification135 party, CashAccount38 account, BranchAndFinancialInstitutionIdentification6 agent) {
        return new Party(get(party, PartyIdentification135::getNm), accountId(account), bic(agent));
    }

    static String remittanceInfo(RemittanceInformation16 remittance) {
        return remittance == null || remittance.getUstrd().isEmpty()
            ? null : String.join(" ", remittance.getUstrd());
    }

    /** Null-safe getter: optional elements arrive as null. */
    static <T, R> R get(T element, Function<T, R> getter) {
        return element == null ? null : getter.apply(element);
    }

    /**
     * Reads a message. The library returns null when the XML is broken, is of
     * another type or declares a DTD, which it rejects to prevent XXE.
     */
    static <T> CreditTransferMessage read(
            String type, String xml, Function<String, T> parser, Function<T, CreditTransferMessage> mapping) {
        T message = xml == null || xml.isBlank() ? null : parser.apply(xml);
        if (message == null) {
            throw new InvalidIso20022MessageException("Not a valid " + type + " message");
        }
        return translatingErrors(type, () -> mapping.apply(message));
    }

    private static <R> R translatingErrors(String type, Supplier<R> action) {
        try {
            return action.get();
        } catch (DomainException e) {
            throw new InvalidIso20022MessageException("Invalid data in " + type + ": " + e.getMessage(), e);
        }
    }

    private static AccountId accountId(CashAccount38 account) {
        AccountIdentification4Choice id = get(account, CashAccount38::getId);
        String iban = get(id, AccountIdentification4Choice::getIBAN);
        if (iban != null) {
            return new Iban(iban);
        }
        String other = get(get(id, AccountIdentification4Choice::getOthr), GenericAccountIdentification1::getId);
        return other == null ? null : new DomesticAccount(other);
    }

    private static Bic bic(BranchAndFinancialInstitutionIdentification6 agent) {
        String bic = get(get(agent, BranchAndFinancialInstitutionIdentification6::getFinInstnId),
            FinancialInstitutionIdentification18::getBICFI);
        return bic == null ? null : new Bic(bic);
    }
}
