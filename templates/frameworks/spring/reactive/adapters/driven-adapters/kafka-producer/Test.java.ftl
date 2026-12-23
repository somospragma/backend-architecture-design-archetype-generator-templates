package ${packageName};

import org.apache.kafka.clients.consumer.Consumer;
import org.apache.kafka.clients.consumer.ConsumerRecord;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.autoconfigure.ImportAutoConfiguration;
import org.springframework.boot.kafka.autoconfigure.KafkaAutoConfiguration;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.context.annotation.Configuration;
import org.springframework.context.annotation.Import;
import org.springframework.kafka.core.ConsumerFactory;
import org.springframework.kafka.core.DefaultKafkaProducerFactory;
import org.springframework.kafka.core.KafkaTemplate;
import org.springframework.kafka.test.EmbeddedKafkaBroker;
import org.springframework.kafka.test.context.EmbeddedKafka;
import org.springframework.kafka.test.utils.KafkaTestUtils;
import reactor.core.publisher.Mono;
import reactor.test.StepVerifier;

import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.util.Map;
import java.util.concurrent.atomic.AtomicReference;

import static org.assertj.core.api.Assertions.assertThat;

/**
 * Behavior of ${adapterName}KafkaProducer against an in-memory broker.
 */
@SpringBootTest(classes = ${adapterName}KafkaProducerTest.TestApplication.class, properties = {
        "spring.kafka.bootstrap-servers=${r"${spring.embedded.kafka.brokers}"}",
        "spring.kafka.consumer.auto-offset-reset=earliest",
        "kafka.producers.${adapterName?lower_case}.topic=" + ${adapterName}KafkaProducerTest.TOPIC
})
@EmbeddedKafka(partitions = 1, topics = ${adapterName}KafkaProducerTest.TOPIC)
class ${adapterName}KafkaProducerTest {

    static final String TOPIC = "orders";

    @Autowired
    private ${adapterName}KafkaProducer producer;
    @Autowired
    private EmbeddedKafkaBroker broker;
    @Autowired
    private ConsumerFactory<String, String> consumerFactory;

    @Test
    void sendsOnlyWhenSubscribedAndLeavesTheProducerThread() {
        AtomicReference<String> thread = new AtomicReference<>();
        Mono<?> never = producer.send("1", "not sent");
        assertThat(never).isNotNull();

        StepVerifier.create(producer.send("1", "sent", Map.of("origin", "test"))
                        .doOnNext(metadata -> thread.set(Thread.currentThread().getName())))
                .assertNext(metadata -> assertThat(metadata.topic()).isEqualTo(TOPIC))
                .verifyComplete();

        assertThat(thread.get()).startsWith("parallel");
        try (Consumer<String, String> consumer = consumerFactory.createConsumer("test", "test")) {
            broker.consumeFromAnEmbeddedTopic(consumer, TOPIC);
            ConsumerRecord<String, String> received = KafkaTestUtils.getSingleRecord(consumer, TOPIC);
            assertThat(received.key()).isEqualTo("1");
            assertThat(received.value()).isEqualTo("sent");
            assertThat(new String(received.headers().lastHeader("origin").value(), StandardCharsets.UTF_8))
                    .isEqualTo("test");
        }
    }

    @Test
    void doesNotBlockTheCallerWhenTheBrokerIsDown() {
        var factory = new DefaultKafkaProducerFactory<String, String>(Map.of(
                "bootstrap.servers", "localhost:1",
                "max.block.ms", "1500",
                "key.serializer", "org.apache.kafka.common.serialization.StringSerializer",
                "value.serializer", "org.apache.kafka.common.serialization.StringSerializer"));
        try {
            var unreachable = new ${adapterName}KafkaProducer(new KafkaTemplate<>(factory), TOPIC);

            long start = System.nanoTime();
            var result = unreachable.send("1", "lost").toFuture();
            assertThat(Duration.ofNanos(System.nanoTime() - start)).isLessThan(Duration.ofSeconds(1));

            StepVerifier.create(Mono.fromFuture(result)).verifyError();
        } finally {
            factory.destroy();
        }
    }

    @Configuration
    @ImportAutoConfiguration(KafkaAutoConfiguration.class)
    @Import(${adapterName}KafkaProducer.class)
    static class TestApplication {
    }
}
