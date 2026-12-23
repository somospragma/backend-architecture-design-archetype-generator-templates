package ${packageName};

import org.apache.kafka.clients.consumer.ConsumerRecord;
import org.apache.kafka.clients.producer.ProducerRecord;
import org.apache.kafka.common.TopicPartition;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.kafka.annotation.KafkaListener;
import org.springframework.kafka.core.KafkaTemplate;
import org.springframework.kafka.support.KafkaHeaders;
import org.springframework.stereotype.Component;
import reactor.core.publisher.Flux;
import reactor.core.publisher.Mono;
import reactor.core.scheduler.Schedulers;
import reactor.util.retry.Retry;

import java.nio.ByteBuffer;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.util.Collection;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.stream.Collectors;

/**
 * Reactive Kafka consumer for ${adapterName}.
 *
 * <p>The listener receives a batch and returns a single Mono. Messages of the same
 * partition run one after the other and partitions run in parallel. Spring commits the
 * batch when the Mono ends and delivers no more messages until then.
 *
 * <p>Delivery is at least once: a restart or a rebalance delivers the batch again, so
 * {@link #process} must be idempotent.
 */
@Component
public class ${adapterName}KafkaConsumer {

    private static final Logger logger = LoggerFactory.getLogger(${adapterName}KafkaConsumer.class);
    private static final Duration DLT_FIRST_BACKOFF = Duration.ofSeconds(1);
    private static final Duration DLT_MAX_BACKOFF = Duration.ofSeconds(30);

    private final KafkaTemplate<String, String> kafkaTemplate;
    private final String dltTopic;
    private final Duration timeout;
    private final long maxAttempts;
    private final Duration firstBackoff;
    private final Duration maxBackoff;

    public ${adapterName}KafkaConsumer(
            KafkaTemplate<String, String> kafkaTemplate,
            @Value("${r"${kafka.consumers."}${adapterName?lower_case}${r".dlt-topic}"}") String dltTopic,
            @Value("${r"${kafka.consumers."}${adapterName?lower_case}${r".timeout:30s}"}") Duration timeout,
            @Value("${r"${kafka.consumers."}${adapterName?lower_case}${r".retry.max-attempts:3}"}") long maxAttempts,
            @Value("${r"${kafka.consumers."}${adapterName?lower_case}${r".retry.first-backoff:1s}"}") Duration firstBackoff,
            @Value("${r"${kafka.consumers."}${adapterName?lower_case}${r".retry.max-backoff:10s}"}") Duration maxBackoff) {
        this.kafkaTemplate = kafkaTemplate;
        this.dltTopic = dltTopic;
        this.timeout = timeout;
        this.maxAttempts = maxAttempts;
        this.firstBackoff = firstBackoff;
        this.maxBackoff = maxBackoff;
    }

    /**
     * Do not let this Mono end with an error: Spring Kafka would log it and commit the
     * whole batch anyway, losing its messages.
     */
    @KafkaListener(
            topics = "${r"${kafka.consumers."}${adapterName?lower_case}${r".topic}"}",
            groupId = "${r"${kafka.consumers."}${adapterName?lower_case}${r".group-id}"}",
            batch = "true")
    public Mono<Void> receive(List<ConsumerRecord<String, String>> records) {
        Collection<List<ConsumerRecord<String, String>>> partitions = byPartition(records);
        return Flux.fromIterable(partitions)
                .flatMap(this::processInOrder, Math.max(1, partitions.size()))
                .then();
    }

    /**
     * Processes one message. An error is retried and, when the attempts run out, the
     * message goes to the dead letter topic. Must not block.
     */
    protected Mono<Void> process(ConsumerRecord<String, String> message) {
        // TODO: read message.value() and call the use case<#if useCaseName?has_content> (${useCaseName})</#if>.
        // Until then every message goes to the dead letter topic, so none is lost.
        return Mono.error(new UnsupportedOperationException("${adapterName}KafkaConsumer.process is not implemented"));
    }

    /** Errors that a new attempt cannot fix go straight to the dead letter topic. */
    protected boolean isRetryable(Throwable error) {
        return !(error instanceof IllegalArgumentException || error instanceof UnsupportedOperationException);
    }

    private static Collection<List<ConsumerRecord<String, String>>> byPartition(
            List<ConsumerRecord<String, String>> records) {
        Map<TopicPartition, List<ConsumerRecord<String, String>>> partitions = records.stream()
                .collect(Collectors.groupingBy(
                        message -> new TopicPartition(message.topic(), message.partition()),
                        LinkedHashMap::new,
                        Collectors.toList()));
        return partitions.values();
    }

    private Mono<Void> processInOrder(List<ConsumerRecord<String, String>> partition) {
        return Flux.fromIterable(partition)
                .concatMap(this::processOrDeadLetter)
                .then()
                // Leaves the thread that polls Kafka free
                .subscribeOn(Schedulers.parallel());
    }

    private Mono<Void> processOrDeadLetter(ConsumerRecord<String, String> message) {
        return Mono.defer(() -> process(message))
                .timeout(timeout)
                .retryWhen(Retry.backoff(maxAttempts - 1, firstBackoff)
                        .maxBackoff(maxBackoff)
                        .filter(this::isRetryable)
                        .onRetryExhaustedThrow((retry, signal) -> signal.failure()))
                .onErrorResume(error -> sendToDeadLetter(message, error));
    }

    /**
     * Tries until the message is saved. Meanwhile the batch stays uncommitted and the
     * consumer paused: stopping is better than losing the message.
     */
    private Mono<Void> sendToDeadLetter(ConsumerRecord<String, String> message, Throwable error) {
        logger.error("Message {}-{}@{} goes to {}",
                message.topic(), message.partition(), message.offset(), dltTopic, error);
        return Mono.fromFuture(() -> kafkaTemplate.send(deadLetter(message, error)))
                // send() can block while it waits for the broker
                .subscribeOn(Schedulers.boundedElastic())
                .retryWhen(Retry.backoff(Long.MAX_VALUE, DLT_FIRST_BACKOFF)
                        .maxBackoff(DLT_MAX_BACKOFF)
                        .doBeforeRetry(signal -> logger.error("Could not write to {}, trying again",
                                dltTopic, signal.failure())))
                // Leaves the thread of the Kafka producer free
                .publishOn(Schedulers.parallel())
                .then();
    }

    private ProducerRecord<String, String> deadLetter(ConsumerRecord<String, String> message, Throwable error) {
        ProducerRecord<String, String> deadLetter =
                new ProducerRecord<>(dltTopic, null, message.key(), message.value(), message.headers());
        deadLetter.headers()
                .add(KafkaHeaders.DLT_ORIGINAL_TOPIC, message.topic().getBytes(StandardCharsets.UTF_8))
                .add(KafkaHeaders.DLT_ORIGINAL_PARTITION,
                        ByteBuffer.allocate(Integer.BYTES).putInt(message.partition()).array())
                .add(KafkaHeaders.DLT_ORIGINAL_OFFSET,
                        ByteBuffer.allocate(Long.BYTES).putLong(message.offset()).array())
                .add(KafkaHeaders.DLT_EXCEPTION_FQCN, error.getClass().getName().getBytes(StandardCharsets.UTF_8))
                .add(KafkaHeaders.DLT_EXCEPTION_MESSAGE,
                        String.valueOf(error.getMessage()).getBytes(StandardCharsets.UTF_8));
        return deadLetter;
    }
}
