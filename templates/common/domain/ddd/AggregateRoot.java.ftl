package ${sharedPackage};

import java.util.ArrayList;
import java.util.List;

/**
 * Base of every aggregate root: keeps the domain events raised by its
 * behaviour until the use case publishes them.
 *
 * Plain Java on purpose: the domain does not depend on frameworks.
 */
public abstract class AggregateRoot {

    private final List<DomainEvent> domainEvents = new ArrayList<>();

    /** Records an event raised by the aggregate's behaviour. */
    protected final void registerEvent(DomainEvent event) {
        domainEvents.add(event);
    }

    /** Returns the pending events and clears them: publish them once. */
    public final List<DomainEvent> pullDomainEvents() {
        List<DomainEvent> events = List.copyOf(domainEvents);
        domainEvents.clear();
        return events;
    }
}
