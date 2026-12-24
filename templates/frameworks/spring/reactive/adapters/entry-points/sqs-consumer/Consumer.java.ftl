package ${packageName};

import io.awspring.cloud.sqs.annotation.SqsListener;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.messaging.Message;
import org.springframework.stereotype.Component;
import reactor.core.publisher.Mono;
import reactor.core.scheduler.Schedulers;

import java.time.Duration;
import java.util.concurrent.CompletableFuture;

/**
 * SQS Consumer for ${adapterName}.
 * Listens to SQS messages and processes them reactively.
 *
 * <p>A message is deleted from the queue only when its Mono completes. If it fails or takes
 * longer than the timeout, SQS delivers it again once its visibility timeout ends.
 */
@Component
public class ${adapterName}SqsConsumer {

    private static final Logger logger = LoggerFactory.getLogger(${adapterName}SqsConsumer.class);

    private final Duration timeout;

    public ${adapterName}SqsConsumer(@Value("${r"${aws.sqs.consumer.timeout:20s}"}") Duration timeout) {
        this.timeout = timeout;
    }

    /**
     * Receives a message. The container waits for the returned future without blocking a thread,
     * so do not subscribe to the Mono here: the message would be deleted before it is processed.
     */
    @SqsListener("${r"${aws.sqs.consumer.queue-name}"}")
    public CompletableFuture<Void> receiveMessage(Message<String> message) {
        return Mono.defer(() -> processMessage(message))
                .subscribeOn(Schedulers.boundedElastic())
                .timeout(timeout)
                .doOnSuccess(result -> logger.info("Message processed: {}", message.getHeaders().getId()))
                .doOnError(error -> logger.error("Message failed, SQS will deliver it again: {}",
                        message.getHeaders().getId(), error))
                .toFuture();
    }

    /**
     * Processes the message reactively. It can receive the same message more than once.
     * Override this method to implement custom message processing logic.
     */
    protected Mono<Void> processMessage(Message<String> message) {
        return Mono.fromRunnable(() -> {
            // Add your business logic here
            // Example: parse JSON, validate, call use case, etc.
        });
    }
}
