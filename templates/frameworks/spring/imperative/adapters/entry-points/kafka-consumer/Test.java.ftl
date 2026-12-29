package ${packageName};

import ${packageName}.config.${adapterName}KafkaConsumerConfig;
import org.apache.kafka.clients.consumer.Consumer;
import org.apache.kafka.clients.consumer.ConsumerRecord;
import org.apache.kafka.clients.producer.ProducerRecord;
import org.apache.kafka.common.TopicPartition;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.autoconfigure.ImportAutoConfiguration;
import org.springframework.boot.kafka.autoconfigure.KafkaAutoConfiguration;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.system.CapturedOutput;
import org.springframework.boot.test.system.OutputCaptureExtension;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.context.annotation.Import;
import org.springframework.kafka.config.KafkaListenerEndpointRegistry;
import org.springframework.kafka.core.ConsumerFactory;
import org.springframework.kafka.core.KafkaTemplate;
import org.springframework.kafka.core.ProducerFactory;
import org.springframework.kafka.listener.ConcurrentMessageListenerContainer;
import org.springframework.kafka.support.KafkaHeaders;
import org.springframework.kafka.support.SendResult;
import org.springframework.kafka.test.EmbeddedKafkaBroker;
import org.springframework.kafka.test.context.EmbeddedKafka;
import org.springframework.kafka.test.utils.KafkaTestUtils;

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
        "kafka.consumers.${adapterName?lower_case}.concurrency=" + ${adapterName}KafkaConsumerTest.PARTITIONS,
        "kafka.consumers.${adapterName?lower_case}.retry.max-attempts=3",
        "kafka.consumers.${adapterName?lower_case}.retry.first-backoff=50ms",
        "kafka.consumers.${adapterName?lower_case}.retry.max-backoff=100ms"
})
@ExtendWith(OutputCaptureExtension.class)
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
        // While the threads join the group, one of them may have every partition
        await().atMost(LIMIT).until(this::everyThreadHasOnePartition);
        // Nothing of the previous test may be in progress
        await().atMost(LIMIT).until(this::everythingIsCommitted);
        consumer.reset();
        template.failingDeadLetters.set(0);
    }

    @Test
    void keepsTheOrderOfEachPartitionAndRunsPartitionsInParallel() {
        // The first messages take the longest: without a sequence, the last ones would end first
        consumer.behavior = message -> pause(60 - 2 * Long.parseLong(message.value()));

        sendToEveryPartition(0, 30);

        await().atMost(LIMIT).until(() -> consumer.processed.size() == 30 * PARTITIONS);
        List<String> expected = IntStream.range(0, 30).mapToObj(String::valueOf).toList();
        for (int partition = 0; partition < PARTITIONS; partition++) {
            assertThat(consumer.processedIn(partition)).isEqualTo(expected);
        }
        assertThat(consumer.mostAtOnce.get()).isBetween(2, PARTITIONS);
        assertThat(consumer.overlaps.get()).isZero();
    }

    @Test
    void retriesAMessageWithoutLettingTheNextOnePass() {
        consumer.behavior = message -> {
            if (message.value().equals("1") && consumer.attemptsOf("1") < 3) {
                throw new IllegalStateException("temporary");
            }
        };

        send(0, "0", "1", "2");

        await().atMost(LIMIT).until(() -> consumer.processed.size() == 3);
        assertThat(consumer.processedIn(0)).containsExactly("0", "1", "2");
        assertThat(consumer.attemptsOf("1")).isEqualTo(3);
    }

    @Test
    void sendsToTheDeadLetterTopicWhenAttemptsRunOutAndGoesOn(CapturedOutput output) {
        consumer.behavior = message -> {
            switch (message.value()) {
                case "fails" -> throw new IllegalStateException("always");
                case "invalid" -> throw new IllegalArgumentException("not a valid message");
                default -> { }
            }
        };

        try (Consumer<String, String> deadLetters = deadLetterConsumer()) {
            send(0, "fails", "invalid", "good");

            List<ConsumerRecord<String, String>> received = poll(deadLetters, 2);
            assertThat(received).extracting(ConsumerRecord::value).containsExactly("fails", "invalid");
            assertThat(header(received.get(0), KafkaHeaders.DLT_ORIGINAL_TOPIC)).isEqualTo(TOPIC);
            assertThat(header(received.get(0), KafkaHeaders.DLT_EXCEPTION_CAUSE_FQCN))
                    .isEqualTo(IllegalStateException.class.getName());
            assertThat(header(received.get(0), KafkaHeaders.DLT_EXCEPTION_MESSAGE)).contains("always");
        }
        await().atMost(LIMIT).until(() -> consumer.processedIn(0).equals(List.of("good")));
        assertThat(consumer.attemptsOf("fails")).isEqualTo(3);
        assertThat(consumer.attemptsOf("invalid")).isEqualTo(1);
        assertThat(output).contains("goes to " + DLT);
    }

    @Test
    void doesNotCommitUntilTheDeadLetterIsSaved() {
        consumer.behavior = message -> {
            if (message.value().equals("bad")) {
                throw new IllegalArgumentException("bad");
            }
        };
        long before = committed(0);
        template.failingDeadLetters.set(Integer.MAX_VALUE);

        try (Consumer<String, String> deadLetters = deadLetterConsumer()) {
            send(0, "bad", "next");
            await().atMost(LIMIT).until(() -> consumer.attemptsOf("bad") > 1);

            assertThat(committed(0)).isEqualTo(before);
            assertThat(consumer.processed).isEmpty();

            template.failingDeadLetters.set(0);
            assertThat(poll(deadLetters, 1)).extracting(ConsumerRecord::value).containsExactly("bad");
        }
        await().atMost(LIMIT).until(() -> committed(0) == before + 2);
        assertThat(consumer.processedIn(0)).containsExactly("next");
    }

    private static void pause(long millis) {
        try {
            Thread.sleep(millis);
        } catch (InterruptedException error) {
            Thread.currentThread().interrupt();
        }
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

    private boolean everyThreadHasOnePartition() {
        return registry.getListenerContainers().stream()
                .flatMap(container -> ((ConcurrentMessageListenerContainer<?, ?>) container).getContainers().stream())
                .filter(thread -> thread.getAssignedPartitions().size() == 1)
                .count() == PARTITIONS;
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
    @Import(${adapterName}KafkaConsumerConfig.class)
    static class TestApplication {

        @Bean
        UnreliableTemplate kafkaTemplate(ProducerFactory<String, String> producerFactory) {
            return new UnreliableTemplate(producerFactory);
        }

        @Bean
        RecordingConsumer consumer() {
            return new RecordingConsumer();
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
        final AtomicInteger mostAtOnce = new AtomicInteger();
        /** Messages that started while another one of their partition was in progress. */
        final AtomicInteger overlaps = new AtomicInteger();
        private final Map<String, Integer> attempts = new ConcurrentHashMap<>();
        /** Partitions with a message in progress. */
        private final Set<Integer> running = ConcurrentHashMap.newKeySet();
        volatile java.util.function.Consumer<ConsumerRecord<String, String>> behavior = message -> { };

        @Override
        protected void process(ConsumerRecord<String, String> message) {
            attempts.merge(message.value(), 1, Integer::sum);
            if (!running.add(message.partition())) {
                overlaps.incrementAndGet();
            }
            mostAtOnce.accumulateAndGet(running.size(), Math::max);
            try {
                behavior.accept(message);
                processed.add(message);
            } finally {
                running.remove(message.partition());
            }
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
            behavior = message -> { };
            processed.clear();
            attempts.clear();
            running.clear();
            mostAtOnce.set(0);
            overlaps.set(0);
        }
    }
}
