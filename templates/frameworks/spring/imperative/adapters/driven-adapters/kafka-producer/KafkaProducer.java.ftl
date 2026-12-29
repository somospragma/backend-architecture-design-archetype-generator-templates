package ${packageName};

import ${portsPackage}.I${entityName}Gateway;
import org.apache.kafka.clients.producer.ProducerRecord;
import org.apache.kafka.clients.producer.RecordMetadata;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.kafka.KafkaException;
import org.springframework.kafka.core.KafkaTemplate;
import org.springframework.stereotype.Component;

import java.nio.charset.StandardCharsets;
import java.util.Map;
import java.util.concurrent.CompletionException;

/**
 * Kafka producer for ${adapterName}.
 *
 * <p>{@code send} returns when the broker confirms the message. If it does not, it throws a
 * {@link KafkaException}, so a message is never lost without the caller knowing it.
 */
@Component
public class ${adapterName}KafkaProducer implements I${entityName}Gateway {

    private final KafkaTemplate<String, String> kafkaTemplate;
    private final String topic;

    public ${adapterName}KafkaProducer(
            KafkaTemplate<String, String> kafkaTemplate,
            @Value("${r"${kafka.producers."}${adapterName?lower_case}${r".topic}"}") String topic) {
        this.kafkaTemplate = kafkaTemplate;
        this.topic = topic;
    }

    /**
     * Sends a message. Messages with the same key go to the same partition, in the order
     * in which they are sent.
     */
    public RecordMetadata send(String key, String payload) {
        return send(key, payload, Map.of());
    }

    public RecordMetadata send(String key, String payload, Map<String, String> headers) {
        try {
            // Kafka ends the wait: max.block.ms and delivery.timeout.ms
            return kafkaTemplate.send(message(key, payload, headers)).join().getRecordMetadata();
        } catch (CompletionException error) {
            throw new KafkaException("Could not send the message to " + topic, error.getCause());
        }
    }

    private ProducerRecord<String, String> message(String key, String payload, Map<String, String> headers) {
        ProducerRecord<String, String> message = new ProducerRecord<>(topic, key, payload);
        headers.forEach((name, value) -> message.headers().add(name, value.getBytes(StandardCharsets.UTF_8)));
        return message;
    }
}
