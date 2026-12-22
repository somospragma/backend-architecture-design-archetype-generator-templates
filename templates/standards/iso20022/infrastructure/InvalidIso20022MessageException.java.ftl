package ${packageName};

/** An ISO 20022 message that cannot be read, or data that does not fit in one. */
public class InvalidIso20022MessageException extends RuntimeException {

    public InvalidIso20022MessageException(String message) {
        super(message);
    }

    public InvalidIso20022MessageException(String message, Throwable cause) {
        super(message, cause);
    }
}
