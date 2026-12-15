package ${sharedPackage};

/**
 * Base of the business rule violations: an aggregate or value object throws
 * it when an operation would break an invariant.
 */
public class DomainException extends RuntimeException {

    public DomainException(String message) {
        super(message);
    }
}
