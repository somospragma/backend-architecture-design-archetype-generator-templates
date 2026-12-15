package ${sharedPackage};

import java.time.Instant;

/**
 * Something that happened in the domain. Events are immutable (records) and
 * named in past tense: ProductCreated, PaymentExecuted.
 */
public interface DomainEvent {

    /** When it happened. */
    Instant occurredOn();
}
