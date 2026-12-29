package ${packageName};

import org.apache.kafka.clients.consumer.Consumer;
import org.apache.kafka.clients.consumer.ConsumerRecord;
import org.apache.kafka.clients.producer.ProducerRecord;
import org.apache.kafka.common.errors.TimeoutException;
import org.apache.kafka.common.serialization.StringSerializer;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.autoconfigure.ImportAutoConfiguration;
import org.springframework.boot.kafka.autoconfigure.KafkaAutoConfiguration;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.context.annotation.Configuration;
import org.springframework.context.annotation.Import;
import org.springframework.kafka.KafkaException;
import org.springframework.kafka.core.ConsumerFactory;
import org.springframework.kafka.core.DefaultKafkaProducerFactory;
import org.springframework.kafka.core.KafkaTemplate;
import org.springframework.kafka.core.ProducerFactory;
import org.springframework.kafka.support.SendResult;
import org.springframework.kafka.test.EmbeddedKafkaBroker;
import org.springframework.kafka.test.context.EmbeddedKafka;
import org.springframework.kafka.test.utils.KafkaTestUtils;

import java.nio.charset.StandardCharsets;
import java.util.Map;
import java.util.concurrent.CompletableFuture;
import java.util.concurrent.TimeUnit;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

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
    @Autowired
    private ProducerFactory<String, String> producerFactory;

    @Test
    void returnsWhenTheBrokerHasTheMessage() {
        try (Consumer<String, String> consumer = consumerFactory.createConsumer("test", "test")) {
            broker.consumeFromAnEmbeddedTopic(consumer, true, TOPIC);

            var metadata = producer.send("1", "sent", Map.of("origin", "test"));

            assertThat(metadata.topic()).isEqualTo(TOPIC);
            ConsumerRecord<String, String> received = KafkaTestUtils.getSingleRecord(consumer, TOPIC);
            assertThat(received.offset()).isEqualTo(metadata.offset());
            assertThat(received.key()).isEqualTo("1");
            assertThat(received.value()).isEqualTo("sent");
            assertThat(new String(received.headers().lastHeader("origin").value(), StandardCharsets.UTF_8))
                    .isEqualTo("test");
        }
    }

    /** The build replaces the Snappy and LZ4 versions of kafka-clients: they must still work. */
    @ParameterizedTest
    @ValueSource(strings = {"snappy", "lz4"})
    void sendsCompressedMessages(String compression) {
        var factory = new DefaultKafkaProducerFactory<String, String>(Map.of(
                "bootstrap.servers", broker.getBrokersAsString(),
                "compression.type", compression,
                "key.serializer", "org.apache.kafka.common.serialization.StringSerializer",
                "value.serializer", "org.apache.kafka.common.serialization.StringSerializer"));
        String payload = compression.repeat(500);
        try (Consumer<String, String> consumer = consumerFactory.createConsumer("test-" + compression, "test")) {
            broker.consumeFromAnEmbeddedTopic(consumer, true, TOPIC);
            var compressed = new ${adapterName}KafkaProducer(new KafkaTemplate<>(factory), TOPIC);

            compressed.send("1", payload);

            assertThat(KafkaTestUtils.getSingleRecord(consumer, TOPIC).value()).isEqualTo(payload);
        } finally {
            factory.destroy();
        }
    }

    @Test
    void failsWhenTheBrokerIsDown() {
        var factory = new DefaultKafkaProducerFactory<>(
                Map.<String, Object>of("bootstrap.servers", "localhost:1", "max.block.ms", "500"),
                new StringSerializer(), new StringSerializer());
        try {
            var unreachable = new ${adapterName}KafkaProducer(new KafkaTemplate<>(factory), TOPIC);

            assertThatThrownBy(() -> unreachable.send("1", "lost")).isInstanceOf(KafkaException.class);
        } finally {
            factory.destroy();
        }
    }

    /** Most errors come after the message leaves: without waiting for them it would be lost in silence. */
    @Test
    void failsWhenTheBrokerDoesNotConfirm() {
        var notConfirmed = new TimeoutException("no answer");
        var template = new KafkaTemplate<>(producerFactory) {
            @Override
            public CompletableFuture<SendResult<String, String>> send(ProducerRecord<String, String> message) {
                return CompletableFuture.supplyAsync(() -> {
                    throw notConfirmed;
                }, CompletableFuture.delayedExecutor(200, TimeUnit.MILLISECONDS));
            }
        };

        assertThatThrownBy(() -> new ${adapterName}KafkaProducer(template, TOPIC).send("1", "lost"))
                .isInstanceOf(KafkaException.class)
                .hasCause(notConfirmed);
    }

    @Configuration
    @ImportAutoConfiguration(KafkaAutoConfiguration.class)
    @Import(${adapterName}KafkaProducer.class)
    static class TestApplication {
    }
}
