package ${packageName};

import org.apache.kafka.clients.consumer.Consumer;
import org.apache.kafka.clients.consumer.ConsumerRecord;
import org.apache.kafka.clients.producer.ProducerRecord;
import org.apache.kafka.common.TopicPartition;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.autoconfigure.ImportAutoConfiguration;
import org.springframework.boot.kafka.autoconfigure.KafkaAutoConfiguration;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.kafka.config.KafkaListenerEndpointRegistry;
import org.springframework.kafka.core.ConsumerFactory;
import org.springframework.kafka.core.KafkaTemplate;
import org.springframework.kafka.core.ProducerFactory;
import org.springframework.kafka.support.KafkaHeaders;
import org.springframework.kafka.support.SendResult;
import org.springframework.kafka.test.EmbeddedKafkaBroker;
import org.springframework.kafka.test.context.EmbeddedKafka;
import org.springframework.kafka.test.utils.ContainerTestUtils;
import org.springframework.kafka.test.utils.KafkaTestUtils;
import reactor.core.publisher.Mono;

import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.Queue;
import java.util.Set;
import java.util.concurrent.CompletableFuture;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.ConcurrentLinkedQueue;
import java.util.concurrent.atomic.AtomicInteger;
import java.util.function.Function;
import java.util.stream.IntStream;

import static org.assertj.core.api.Assertions.assertThat;
import static org.awaitility.Awaitility.await;

/**
 * Behavior of ${adapterName}KafkaConsumer against an in-memory broker.
 */
@SpringBootTest(classes = ${adapterName}KafkaConsumerTest.TestApplication.class, properties = {
        "spring.kafka.bootstrap-servers=${r"${spring.embedded.kafka.brokers}"}",
        "spring.kafka.consumer.auto-offset-reset=earliest",
        "kafka.consumers.${adapterName?lower_case}.topic=" + ${adapterName}KafkaConsumerTest.TOPIC,
        "kafka.consumers.${adapterName?lower_case}.dlt-topic=" + ${adapterName}KafkaConsumerTest.DLT,
        "kafka.consumers.${adapterName?lower_case}.group-id=" + ${adapterName}KafkaConsumerTest.GROUP,
        "kafka.consumers.${adapterName?lower_case}.timeout=2s",
        "kafka.consumers.${adapterName?lower_case}.retry.max-attempts=3",
        "kafka.consumers.${adapterName?lower_case}.retry.first-backoff=50ms",
        "kafka.consumers.${adapterName?lower_case}.retry.max-backoff=100ms"
})
@EmbeddedKafka(partitions = ${adapterName}KafkaConsumerTest.PARTITIONS,
        topics = {${adapterName}KafkaConsumerTest.TOPIC, ${adapterName}KafkaConsumerTest.DLT})
class ${adapterName}KafkaConsumerTest {

    static final String TOPIC = "orders";
    static final String DLT = "orders-dlt";
    static final String GROUP = "orders-group";
    static final int PARTITIONS = 3;
    private static final Duration LIMIT = Duration.ofSeconds(20);

    @Autowired
    private RecordingConsumer consumer;
    @Autowired
    private UnreliableTemplate template;
    @Autowired
    private EmbeddedKafkaBroker broker;
    @Autowired
    private ConsumerFactory<String, String> consumerFactory;
    @Autowired
    private KafkaListenerEndpointRegistry registry;

    @BeforeEach
    void setUp() {
        registry.getListenerContainers()
                .forEach(container -> ContainerTestUtils.waitForAssignment(container, PARTITIONS));
        // Nothing of the previous test may be in progress
        await().atMost(LIMIT).until(this::everythingIsCommitted);
        consumer.reset();
        template.failingDeadLetters.set(0);
    }

    @Test
    void keepsTheOrderOfEachPartitionAndRunsPartitionsInParallel() {
        // The first messages take the longest: without a sequence, the last ones would end first
        consumer.behavior = message -> Mono.delay(Duration.ofMillis(60 - 2 * Long.parseLong(message.value()))).then();

        sendToEveryPartition(0, 30);

        await().atMost(LIMIT).until(() -> consumer.processed.size() == 30 * PARTITIONS);
        List<String> expected = IntStream.range(0, 30).mapToObj(String::valueOf).toList();
        for (int partition = 0; partition < PARTITIONS; partition++) {
            assertThat(consumer.processedIn(partition)).isEqualTo(expected);
        }
        assertThat(consumer.mostAtOnce.get()).isBetween(2, PARTITIONS);
        assertThat(consumer.overlaps.get()).isZero();
        assertThat(consumer.threads).noneMatch(thread -> thread.contains("KafkaListenerEndpointContainer"));
    }

    @Test
    void retriesAMessageWithoutLettingTheNextOnePass() {
        consumer.behavior = message -> message.value().equals("1") && consumer.attemptsOf("1") < 3
                ? Mono.error(new IllegalStateException("temporary"))
                : Mono.empty();

        send(0, "0", "1", "2");

        await().atMost(LIMIT).until(() -> consumer.processed.size() == 3);
        assertThat(consumer.processedIn(0)).containsExactly("0", "1", "2");
        assertThat(consumer.attemptsOf("1")).isEqualTo(3);
    }

    @Test
    void sendsToTheDeadLetterTopicWhenAttemptsRunOutAndGoesOn() {
        consumer.behavior = message -> switch (message.value()) {
            case "fails" -> Mono.error(new IllegalStateException("always"));
            case "invalid" -> throw new IllegalArgumentException("not a valid message");
            case "hangs" -> Mono.never();
            default -> Mono.empty();
        };

        try (Consumer<String, String> deadLetters = deadLetterConsumer()) {
            send(0, "fails", "invalid", "hangs", "good");

            List<ConsumerRecord<String, String>> received = poll(deadLetters, 3);
            assertThat(received).extracting(ConsumerRecord::value).containsExactly("fails", "invalid", "hangs");
            assertThat(header(received.get(0), KafkaHeaders.DLT_ORIGINAL_TOPIC)).isEqualTo(TOPIC);
            assertThat(header(received.get(0), KafkaHeaders.DLT_EXCEPTION_MESSAGE)).isEqualTo("always");
        }
        await().atMost(LIMIT).until(() -> consumer.processedIn(0).equals(List.of("good")));
        assertThat(consumer.attemptsOf("fails")).isEqualTo(3);
        assertThat(consumer.attemptsOf("invalid")).isEqualTo(1);
    }

    @Test
    void doesNotCommitUntilTheDeadLetterIsSaved() {
        consumer.behavior = message -> message.value().equals("bad")
                ? Mono.error(new IllegalArgumentException("bad"))
                : Mono.empty();
        long before = committed(0);
        template.failingDeadLetters.set(2);

        try (Consumer<String, String> deadLetters = deadLetterConsumer()) {
            send(0, "bad");
            await().atMost(LIMIT).until(() -> template.failingDeadLetters.get() < 2);
            send(0, "next");

            assertThat(committed(0)).isEqualTo(before);
            assertThat(consumer.processed).isEmpty();

            assertThat(poll(deadLetters, 1)).extracting(ConsumerRecord::value).containsExactly("bad");
        }
        await().atMost(LIMIT).until(() -> committed(0) == before + 2);
        assertThat(consumer.processedIn(0)).containsExactly("next");
    }

    @Test
    void deliversNothingElseUntilTheBatchIsCommitted() {
        CompletableFuture<Void> gate = new CompletableFuture<>();
        consumer.behavior = message -> message.value().equals("slow")
                ? Mono.fromFuture(gate, true)
                : Mono.empty();
        long before = committed(0);

        send(0, "slow");
        await().atMost(LIMIT).until(() -> consumer.attemptsOf("slow") == 1);
        send(1, "waits");

        await().during(Duration.ofSeconds(1)).atMost(LIMIT).until(() -> consumer.attemptsOf("waits") == 0);
        assertThat(committed(0)).isEqualTo(before);

        gate.complete(null);
        await().atMost(LIMIT).until(() -> consumer.attemptsOf("waits") == 1 && committed(0) == before + 1);
    }

    private void sendToEveryPartition(int from, int to) {
        for (int value = from; value < to; value++) {
            for (int partition = 0; partition < PARTITIONS; partition++) {
                send(partition, String.valueOf(value));
            }
        }
    }

    private void send(int partition, String... values) {
        for (String value : values) {
            template.send(TOPIC, partition, "key-" + partition, value).join();
        }
    }

    private Consumer<String, String> deadLetterConsumer() {
        Consumer<String, String> deadLetters = consumerFactory.createConsumer("dead-letters", "test");
        broker.consumeFromAnEmbeddedTopic(deadLetters, true, DLT);
        return deadLetters;
    }

    private static List<ConsumerRecord<String, String>> poll(Consumer<String, String> source, int count) {
        List<ConsumerRecord<String, String>> received = new ArrayList<>();
        KafkaTestUtils.getRecords(source, LIMIT, count).forEach(received::add);
        return received;
    }

    private static String header(ConsumerRecord<String, String> message, String name) {
        return new String(message.headers().lastHeader(name).value(), StandardCharsets.UTF_8);
    }

    private boolean everythingIsCommitted() {
        List<TopicPartition> partitions = IntStream.range(0, PARTITIONS)
                .mapToObj(partition -> new TopicPartition(TOPIC, partition))
                .toList();
        try (Consumer<String, String> reader = consumerFactory.createConsumer(GROUP, "reader")) {
            return reader.endOffsets(partitions).entrySet().stream()
                    .allMatch(end -> committed(end.getKey().partition()) == end.getValue());
        }
    }

    private long committed(int partition) {
        TopicPartition topicPartition = new TopicPartition(TOPIC, partition);
        try (Consumer<String, String> reader = consumerFactory.createConsumer(GROUP, "reader")) {
            var offset = reader.committed(Set.of(topicPartition)).get(topicPartition);
            return offset == null ? 0 : offset.offset();
        }
    }

    @Configuration
    @ImportAutoConfiguration(KafkaAutoConfiguration.class)
    static class TestApplication {

        @Bean
        UnreliableTemplate kafkaTemplate(ProducerFactory<String, String> producerFactory) {
            return new UnreliableTemplate(producerFactory);
        }

        @Bean
        RecordingConsumer consumer(
                UnreliableTemplate template,
                @Value("${r"${kafka.consumers."}${adapterName?lower_case}${r".timeout}"}") Duration timeout) {
            return new RecordingConsumer(template, timeout);
        }
    }

    /** Fails the first messages it is asked to send to the dead letter topic. */
    static class UnreliableTemplate extends KafkaTemplate<String, String> {

        final AtomicInteger failingDeadLetters = new AtomicInteger();

        UnreliableTemplate(ProducerFactory<String, String> producerFactory) {
            super(producerFactory);
        }

        @Override
        public CompletableFuture<SendResult<String, String>> send(ProducerRecord<String, String> message) {
            if (message.topic().equals(DLT) && failingDeadLetters.getAndUpdate(n -> Math.max(0, n - 1)) > 0) {
                return CompletableFuture.failedFuture(new IllegalStateException("the topic is not available"));
            }
            return super.send(message);
        }
    }

    static class RecordingConsumer extends ${adapterName}KafkaConsumer {

        final Queue<ConsumerRecord<String, String>> processed = new ConcurrentLinkedQueue<>();
        final Set<String> threads = ConcurrentHashMap.newKeySet();
        final AtomicInteger mostAtOnce = new AtomicInteger();
        /** Messages that started while another one of their partition was in progress. */
        final AtomicInteger overlaps = new AtomicInteger();
        private final Map<String, Integer> attempts = new ConcurrentHashMap<>();
        /** Partitions with a message in progress. */
        private final Set<Integer> running = ConcurrentHashMap.newKeySet();
        volatile Function<ConsumerRecord<String, String>, Mono<Void>> behavior = message -> Mono.empty();

        RecordingConsumer(KafkaTemplate<String, String> template, Duration timeout) {
            super(template, DLT, timeout, 3, Duration.ofMillis(50), Duration.ofMillis(100));
        }

        @Override
        protected Mono<Void> process(ConsumerRecord<String, String> message) {
            attempts.merge(message.value(), 1, Integer::sum);
            threads.add(Thread.currentThread().getName());
            return Mono.defer(() -> {
                if (!running.add(message.partition())) {
                    overlaps.incrementAndGet();
                }
                mostAtOnce.accumulateAndGet(running.size(), Math::max);
                return behavior.apply(message);
            })
                    .doOnSuccess(nothing -> processed.add(message))
                    // Before the next message starts, unlike doFinally
                    .doOnTerminate(() -> running.remove(message.partition()))
                    .doOnCancel(() -> running.remove(message.partition()));
        }

        int attemptsOf(String value) {
            return attempts.getOrDefault(value, 0);
        }

        List<String> processedIn(int partition) {
            return processed.stream()
                    .filter(message -> message.partition() == partition)
                    .map(ConsumerRecord::value)
                    .toList();
        }

        void reset() {
            behavior = message -> Mono.empty();
            processed.clear();
            threads.clear();
            attempts.clear();
            running.clear();
            mostAtOnce.set(0);
            overlaps.set(0);
        }
    }
}
