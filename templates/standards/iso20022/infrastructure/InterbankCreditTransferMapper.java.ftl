package ${packageName};

import static ${packageName}.Iso20022Elements.account;
import static ${packageName}.Iso20022Elements.agent;
import static ${packageName}.Iso20022Elements.get;
import static ${packageName}.Iso20022Elements.party;
import static ${packageName}.Iso20022Elements.remittance;
import static ${packageName}.Iso20022Elements.remittanceInfo;

import com.prowidesoftware.swift.model.mx.MxPacs00800108;
import com.prowidesoftware.swift.model.mx.dic.ActiveCurrencyAndAmount;
import com.prowidesoftware.swift.model.mx.dic.ChargeBearerType1Code;
import com.prowidesoftware.swift.model.mx.dic.CreditTransferTransaction39;
import com.prowidesoftware.swift.model.mx.dic.FIToFICustomerCreditTransferV08;
import com.prowidesoftware.swift.model.mx.dic.GroupHeader93;
import com.prowidesoftware.swift.model.mx.dic.PaymentIdentification7;
import com.prowidesoftware.swift.model.mx.dic.SettlementInstruction7;
import com.prowidesoftware.swift.model.mx.dic.SettlementMethod1Code;
import ${modelPackage}.shared.Money;
import java.time.LocalDate;
import java.util.List;

/**
 * pacs.008.001.08, a credit transfer between banks. Covers the elements in
 * {@link CreditTransfer}; add here the ones your clearing system requires.
 */
public class InterbankCreditTransferMapper {

    private static final String TYPE = "pacs.008.001.08";

    // Agreed with the clearing system: settled through it, each party pays its charges
    private static final SettlementMethod1Code SETTLEMENT_METHOD = SettlementMethod1Code.CLRG;
    private static final ChargeBearerType1Code CHARGE_BEARER = ChargeBearerType1Code.SHAR;

    public String toXml(CreditTransferMessage message) {
        FIToFICustomerCreditTransferV08 body = new FIToFICustomerCreditTransferV08()
            .setGrpHdr(new GroupHeader93()
                .setMsgId(message.messageId())
                .setCreDtTm(message.createdAt())
                .setNbOfTxs(String.valueOf(message.transfers().size()))
                .setSttlmInf(new SettlementInstruction7().setSttlmMtd(SETTLEMENT_METHOD)));
        message.transfers().forEach(transfer -> body.addCdtTrfTxInf(transaction(transfer)));
        return new MxPacs00800108().setFIToFICstmrCdtTrf(body).document();
    }

    /** @throws InvalidIso20022MessageException if it is not a valid pacs.008.001.08 */
    public CreditTransferMessage fromXml(String xml) {
        return Iso20022Elements.read(TYPE, xml, MxPacs00800108::parse, InterbankCreditTransferMapper::message);
    }

    private static CreditTransferTransaction39 transaction(CreditTransfer transfer) {
        Money amount = transfer.amount();
        return new CreditTransferTransaction39()
            .setPmtId(new PaymentIdentification7().setEndToEndId(transfer.endToEndId()))
            .setIntrBkSttlmAmt(new ActiveCurrencyAndAmount()
                .setValue(amount.amount())
                .setCcy(amount.currency().getCurrencyCode()))
            .setIntrBkSttlmDt(transfer.date())
            .setChrgBr(CHARGE_BEARER)
            .setDbtr(party(transfer.debtor()))
            .setDbtrAcct(account(transfer.debtor()))
            .setDbtrAgt(agent(transfer.debtor()))
            .setCdtr(party(transfer.creditor()))
            .setCdtrAcct(account(transfer.creditor()))
            .setCdtrAgt(agent(transfer.creditor()))
            .setRmtInf(remittance(transfer));
    }

    private static CreditTransferMessage message(MxPacs00800108 mx) {
        FIToFICustomerCreditTransferV08 body = mx.getFIToFICstmrCdtTrf();
        GroupHeader93 header = get(body, FIToFICustomerCreditTransferV08::getGrpHdr);
        LocalDate groupDate = get(header, GroupHeader93::getIntrBkSttlmDt);
        List<CreditTransfer> transfers = body == null ? List.of()
            : body.getCdtTrfTxInf().stream().map(transaction -> transfer(transaction, groupDate)).toList();
        return new CreditTransferMessage(
            get(header, GroupHeader93::getMsgId), get(header, GroupHeader93::getCreDtTm), transfers);
    }

    /** The settlement date may come once for the whole group. */
    private static CreditTransfer transfer(CreditTransferTransaction39 transaction, LocalDate groupDate) {
        ActiveCurrencyAndAmount amount = transaction.getIntrBkSttlmAmt();
        LocalDate date = transaction.getIntrBkSttlmDt();
        return new CreditTransfer(
            get(transaction.getPmtId(), PaymentIdentification7::getEndToEndId),
            amount == null ? null : Money.of(amount.getValue(), amount.getCcy()),
            party(transaction.getDbtr(), transaction.getDbtrAcct(), transaction.getDbtrAgt()),
            party(transaction.getCdtr(), transaction.getCdtrAcct(), transaction.getCdtrAgt()),
            date == null ? groupDate : date,
            remittanceInfo(transaction.getRmtInf()));
    }
}
