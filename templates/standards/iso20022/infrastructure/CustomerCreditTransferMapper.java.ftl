package ${packageName};

import static ${packageName}.Iso20022Elements.account;
import static ${packageName}.Iso20022Elements.agent;
import static ${packageName}.Iso20022Elements.get;
import static ${packageName}.Iso20022Elements.party;
import static ${packageName}.Iso20022Elements.remittance;
import static ${packageName}.Iso20022Elements.remittanceInfo;

import com.prowidesoftware.swift.model.mx.MxPain00100109;
import com.prowidesoftware.swift.model.mx.dic.ActiveOrHistoricCurrencyAndAmount;
import com.prowidesoftware.swift.model.mx.dic.AmountType4Choice;
import com.prowidesoftware.swift.model.mx.dic.CreditTransferTransaction34;
import com.prowidesoftware.swift.model.mx.dic.CustomerCreditTransferInitiationV09;
import com.prowidesoftware.swift.model.mx.dic.DateAndDateTime2Choice;
import com.prowidesoftware.swift.model.mx.dic.GroupHeader85;
import com.prowidesoftware.swift.model.mx.dic.PaymentIdentification6;
import com.prowidesoftware.swift.model.mx.dic.PaymentInstruction30;
import com.prowidesoftware.swift.model.mx.dic.PaymentMethod3Code;
import ${modelPackage}.shared.Money;
import ${packageName}.CreditTransfer.Party;
import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.stream.Collectors;

/**
 * pain.001.001.09, a customer asking its bank to make transfers. Covers the
 * elements in {@link CreditTransfer}; add here the ones your bank requires.
 */
public class CustomerCreditTransferMapper {

    private static final String TYPE = "pain.001.001.09";

    /** What the transfers of one payment instruction have in common. */
    private record Instruction(Party debtor, LocalDate date) {
    }

    public String toXml(CreditTransferMessage message) {
        Party initiator = message.transfers().get(0).debtor();
        CustomerCreditTransferInitiationV09 body = new CustomerCreditTransferInitiationV09()
            .setGrpHdr(new GroupHeader85()
                .setMsgId(message.messageId())
                .setCreDtTm(message.createdAt())
                .setNbOfTxs(String.valueOf(message.transfers().size()))
                .setInitgPty(party(initiator)));

        Map<Instruction, List<CreditTransfer>> instructions = message.transfers().stream()
            .collect(Collectors.groupingBy(transfer -> new Instruction(transfer.debtor(), transfer.date()),
                LinkedHashMap::new, Collectors.toList()));
        instructions.forEach((instruction, transfers) ->
            body.addPmtInf(instruction(String.valueOf(body.getPmtInf().size() + 1), instruction, transfers)));
        return new MxPain00100109().setCstmrCdtTrfInitn(body).document();
    }

    /** @throws InvalidIso20022MessageException if it is not a valid pain.001.001.09 */
    public CreditTransferMessage fromXml(String xml) {
        return Iso20022Elements.read(TYPE, xml, MxPain00100109::parse, CustomerCreditTransferMapper::message);
    }

    private static PaymentInstruction30 instruction(
            String id, Instruction instruction, List<CreditTransfer> transfers) {
        PaymentInstruction30 payment = new PaymentInstruction30()
            .setPmtInfId(id)
            .setPmtMtd(PaymentMethod3Code.TRF)
            .setReqdExctnDt(new DateAndDateTime2Choice().setDt(instruction.date()))
            .setDbtr(party(instruction.debtor()))
            .setDbtrAcct(account(instruction.debtor()))
            .setDbtrAgt(agent(instruction.debtor()));
        transfers.forEach(transfer -> payment.addCdtTrfTxInf(transaction(transfer)));
        return payment;
    }

    private static CreditTransferTransaction34 transaction(CreditTransfer transfer) {
        Money amount = transfer.amount();
        return new CreditTransferTransaction34()
            .setPmtId(new PaymentIdentification6().setEndToEndId(transfer.endToEndId()))
            .setAmt(new AmountType4Choice().setInstdAmt(new ActiveOrHistoricCurrencyAndAmount()
                .setValue(amount.amount())
                .setCcy(amount.currency().getCurrencyCode())))
            .setCdtr(party(transfer.creditor()))
            .setCdtrAcct(account(transfer.creditor()))
            .setCdtrAgt(agent(transfer.creditor()))
            .setRmtInf(remittance(transfer));
    }

    private static CreditTransferMessage message(MxPain00100109 mx) {
        CustomerCreditTransferInitiationV09 body = mx.getCstmrCdtTrfInitn();
        GroupHeader85 header = get(body, CustomerCreditTransferInitiationV09::getGrpHdr);
        List<CreditTransfer> transfers = body == null ? List.of()
            : body.getPmtInf().stream()
                .flatMap(payment -> payment.getCdtTrfTxInf().stream()
                    .map(transaction -> transfer(payment, transaction)))
                .toList();
        return new CreditTransferMessage(
            get(header, GroupHeader85::getMsgId), get(header, GroupHeader85::getCreDtTm), transfers);
    }

    private static CreditTransfer transfer(PaymentInstruction30 payment, CreditTransferTransaction34 transaction) {
        ActiveOrHistoricCurrencyAndAmount amount = get(transaction.getAmt(), AmountType4Choice::getInstdAmt);
        return new CreditTransfer(
            get(transaction.getPmtId(), PaymentIdentification6::getEndToEndId),
            amount == null ? null : Money.of(amount.getValue(), amount.getCcy()),
            party(payment.getDbtr(), payment.getDbtrAcct(), payment.getDbtrAgt()),
            party(transaction.getCdtr(), transaction.getCdtrAcct(), transaction.getCdtrAgt()),
            date(payment.getReqdExctnDt()),
            remittanceInfo(transaction.getRmtInf()));
    }

    /** The bank may be asked for a day or for a moment. */
    private static LocalDate date(DateAndDateTime2Choice requested) {
        LocalDate day = get(requested, DateAndDateTime2Choice::getDt);
        return day != null ? day
            : get(get(requested, DateAndDateTime2Choice::getDtTm), OffsetDateTime::toLocalDate);
    }
}
