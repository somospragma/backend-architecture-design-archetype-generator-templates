package ${packageName};

import java.time.OffsetDateTime;
import java.time.temporal.ChronoUnit;
import java.util.List;

/**
 * A message with one or more transfers.
 *
 * @param messageId unique per sender; use it to discard repeated messages
 * @param createdAt with milliseconds at most, the precision of the messages
 */
public record CreditTransferMessage(String messageId, OffsetDateTime createdAt, List<CreditTransfer> transfers) {

    private static final int MAX_REFERENCE = 35;

    public CreditTransferMessage {
        CreditTransfer.requireText("messageId", messageId, MAX_REFERENCE);
        CreditTransfer.require("createdAt", createdAt);
        if (transfers == null || transfers.isEmpty()) {
            throw new InvalidIso20022MessageException("a message needs at least one transfer");
        }
        createdAt = createdAt.truncatedTo(ChronoUnit.MILLIS);
        transfers = List.copyOf(transfers);
    }
}
