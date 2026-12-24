package ${packageName};

import io.awspring.cloud.sqs.config.SqsBootstrapConfiguration;
import ${packageName}.config.${adapterName}SqsConsumerConfig;
import org.elasticmq.rest.sqs.SQSRestServer;
import org.elasticmq.rest.sqs.SQSRestServerBuilder;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.context.annotation.Import;
import org.springframework.messaging.Message;
import org.springframework.test.annotation.DirtiesContext;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import reactor.core.publisher.Mono;
import software.amazon.awssdk.services.sqs.SqsAsyncClient;
import software.amazon.awssdk.services.sqs.model.QueueAttributeName;

import java.time.Duration;
import java.util.Map;
import java.util.Queue;
import java.util.Set;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.ConcurrentLinkedQueue;
import java.util.concurrent.atomic.AtomicInteger;
import java.util.function.Function;
import java.util.stream.IntStream;

import static org.assertj.core.api.Assertions.assertThat;
import static org.awaitility.Awaitility.await;

/**
 * Behavior of ${adapterName}SqsConsumer against an in-memory queue.
 */
@SpringBootTest(classes = ${adapterName}SqsConsumerTest.TestApplication.class,
        webEnvironment = SpringBootTest.WebEnvironment.NONE, properties = {
        "aws.sqs.consumer.queue-name=" + ${adapterName}SqsConsumerTest.QUEUE,
        "aws.sqs.consumer.access-key=test",
        "aws.sqs.consumer.secret-key=test",
        "aws.sqs.consumer.poll-timeout=1",
        "aws.sqs.consumer.timeout=3s"
})
@DirtiesContext
class ${adapterName}SqsConsumerTest {

    static final String QUEUE = "orders";
    private static final Duration LIMIT = Duration.ofSeconds(20);
    private static final SQSRestServer SERVER =
            SQSRestServerBuilder.withInterface("localhost").withDynamicPort().start();

    @Autowired
    private RecordingConsumer consumer;
    @Autowired
    private SqsAsyncClient sqs;
    private String queueUrl;

    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry registry) {
        int port = SERVER.waitUntilStarted().localAddress().getPort();
        registry.add("aws.sqs.consumer.endpoint", () -> "http://localhost:" + port);
    }

    @AfterAll
    static void stop() {
        SERVER.stopAndWait();
    }

    @BeforeEach
    void setUp() {
        queueUrl = sqs.createQueue(request -> request.queueName(QUEUE)).join().queueUrl();
        visibilityTimeout(4);
        consumer.reset();
    }

    @Test
    void deletesTheMessagesItProcesses() {
        IntStream.range(0, 20).forEach(number -> send("message-" + number));

        await().atMost(LIMIT).until(() -> consumer.processed.size() == 20 && messagesInQueue() == 0);
        assertThat(consumer.attempts).hasSize(20).allSatisfy((body, attempts) -> assertThat(attempts).isOne());
    }

    @Test
    void keepsTheMessageInTheQueueWhileItIsInProgress() {
        // Deletions are sent in batches every second: the message has to take longer
        AtomicInteger inQueueBeforeEnding = new AtomicInteger();
        consumer.behavior = body -> Mono.delay(Duration.ofSeconds(2))
                .then(Mono.fromRunnable(() -> inQueueBeforeEnding.set(messagesInQueue())));

        send("slow");

        await().atMost(LIMIT).until(() -> consumer.processed.size() == 1 && messagesInQueue() == 0);
        assertThat(inQueueBeforeEnding).hasValue(1);
        assertThat(consumer.attempts).isEqualTo(Map.of("slow", 1));
    }

    @Test
    void receivesAgainTheMessagesThatFail() {
        Set<String> temporary = Set.of("fails", "throws", "hangs");
        consumer.behavior = body -> {
            if (!temporary.contains(body) || consumer.attempts.get(body) > 1) {
                return Mono.empty();
            }
            return switch (body) {
                case "fails" -> Mono.delay(Duration.ofMillis(100)).then(Mono.error(new IllegalStateException("fails")));
                case "throws" -> throw new IllegalStateException("throws");
                default -> Mono.never();
            };
        };

        temporary.forEach(this::send);
        send("good");

        await().atMost(LIMIT).until(() -> consumer.processed.size() == 4 && messagesInQueue() == 0);
        assertThat(consumer.attempts).isEqualTo(Map.of("fails", 2, "throws", 2, "hangs", 2, "good", 1));
    }

    private void send(String body) {
        sqs.sendMessage(request -> request.queueUrl(queueUrl).messageBody(body)).join();
    }

    private void visibilityTimeout(int seconds) {
        sqs.setQueueAttributes(request -> request.queueUrl(queueUrl)
                .attributes(Map.of(QueueAttributeName.VISIBILITY_TIMEOUT, String.valueOf(seconds)))).join();
    }

    /** Waiting messages plus the ones delivered and not deleted yet. */
    private int messagesInQueue() {
        return sqs.getQueueAttributes(request -> request.queueUrl(queueUrl).attributeNames(
                        QueueAttributeName.APPROXIMATE_NUMBER_OF_MESSAGES,
                        QueueAttributeName.APPROXIMATE_NUMBER_OF_MESSAGES_NOT_VISIBLE))
                .join().attributes().values().stream().mapToInt(Integer::parseInt).sum();
    }

    @Configuration
    @Import({SqsBootstrapConfiguration.class, ${adapterName}SqsConsumerConfig.class})
    static class TestApplication {

        @Bean
        RecordingConsumer consumer(@Value("${r"${aws.sqs.consumer.timeout}"}") Duration timeout) {
            return new RecordingConsumer(timeout);
        }
    }

    static class RecordingConsumer extends ${adapterName}SqsConsumer {

        final Queue<String> processed = new ConcurrentLinkedQueue<>();
        final Map<String, Integer> attempts = new ConcurrentHashMap<>();
        volatile Function<String, Mono<Void>> behavior = body -> Mono.empty();

        RecordingConsumer(Duration timeout) {
            super(timeout);
        }

        @Override
        protected Mono<Void> processMessage(Message<String> message) {
            String body = message.getPayload();
            attempts.merge(body, 1, Integer::sum);
            return behavior.apply(body).doOnSuccess(result -> processed.add(body));
        }

        void reset() {
            processed.clear();
            attempts.clear();
            behavior = body -> Mono.empty();
        }
    }
}
