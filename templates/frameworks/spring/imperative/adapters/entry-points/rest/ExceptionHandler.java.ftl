package ${packageName};

import java.time.LocalDateTime;
import java.util.HashMap;
import java.util.Map;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.HttpStatusCode;
import org.springframework.http.ProblemDetail;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.MethodArgumentNotValidException;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.RestControllerAdvice;
import org.springframework.web.context.request.WebRequest;
import org.springframework.web.servlet.mvc.method.annotation.ResponseEntityExceptionHandler;

/**
 * Global exception handler for REST controllers.
 * The base class gives each Spring MVC error its own status (unknown route
 * 404, malformed parameter or body 400, wrong method 405...); this class adds
 * the errors of the application and writes all of them in the same format.
 */
@RestControllerAdvice
public class ${controllerName}ExceptionHandler extends ResponseEntityExceptionHandler {

  private static final Logger LOG = LoggerFactory.getLogger(${controllerName}ExceptionHandler.class);

  @ExceptionHandler(IllegalArgumentException.class)
  public ResponseEntity<Object> handleIllegalArgumentException(IllegalArgumentException ex, WebRequest request) {
    return buildErrorResponse(HttpStatus.BAD_REQUEST, ex.getMessage(), new HttpHeaders(), request);
  }

  /** Unexpected errors: the detail goes to the log, never to the client. */
  @ExceptionHandler(Exception.class)
  public ResponseEntity<Object> handleUnexpectedException(Exception ex, WebRequest request) {
    LOG.error("Unexpected error", ex);
    return buildErrorResponse(
        HttpStatus.INTERNAL_SERVER_ERROR, "An unexpected error occurred", new HttpHeaders(), request);
  }

  @Override
  protected ResponseEntity<Object> handleMethodArgumentNotValid(
      MethodArgumentNotValidException ex, HttpHeaders headers, HttpStatusCode status, WebRequest request) {
    Map<String, String> errors = new HashMap<>();
    ex.getBindingResult().getFieldErrors()
        .forEach(error -> errors.put(error.getField(), error.getDefaultMessage()));

    Map<String, Object> body = errorBody(status, "Validation failed", request);
    body.put("errors", errors);
    return new ResponseEntity<>(body, headers, status);
  }

  @Override
  protected ResponseEntity<Object> createResponseEntity(
      Object body, HttpHeaders headers, HttpStatusCode status, WebRequest request) {
    String message = body instanceof ProblemDetail problem ? problem.getDetail() : null;
    return buildErrorResponse(status, message, headers, request);
  }

  private ResponseEntity<Object> buildErrorResponse(
      HttpStatusCode status, String message, HttpHeaders headers, WebRequest request) {
    return new ResponseEntity<>(errorBody(status, message, request), headers, status);
  }

  private Map<String, Object> errorBody(HttpStatusCode status, String message, WebRequest request) {
    HttpStatus known = HttpStatus.resolve(status.value());
    Map<String, Object> body = new HashMap<>();
    body.put("timestamp", LocalDateTime.now());
    body.put("status", status.value());
    body.put("error", known == null ? "Error" : known.getReasonPhrase());
    body.put("message", message);
    body.put("path", request.getDescription(false).replace("uri=", ""));
    return body;
  }
}
