package ${packageName};

import ${portsPackage}.I${entityName}Gateway;
import org.apache.kafka.clients.producer.ProducerRecord;
import org.apache.kafka.clients.producer.RecordMetadata;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.kafka.core.KafkaTemplate;
import org.springframework.kafka.support.SendResult;
import org.springframework.stereotype.Component;
import reactor.core.publisher.Mono;
import reactor.core.scheduler.Schedulers;

import java.nio.charset.StandardCharsets;
import java.util.Map;

/**
 * Reactive Kafka producer for ${adapterName}.
 *
 * <p>Nothing is sent until the Mono is subscribed. It ends when the broker confirms the
 * message, or with an error if it does not.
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
     * Sends a message. Messages with the same key go to the same partition. To keep their
     * order, send them one after the other, for example with {@code concatMap}.
     */
    public Mono<RecordMetadata> send(String key, String payload) {
        return send(key, payload, Map.of());
    }

    public Mono<RecordMetadata> send(String key, String payload, Map<String, String> headers) {
        return Mono.fromFuture(() -> kafkaTemplate.send(message(key, payload, headers)))
                // send() can block while it waits for the broker
                .subscribeOn(Schedulers.boundedElastic())
                // Leaves the thread of the Kafka producer free
                .publishOn(Schedulers.parallel())
                .map(SendResult::getRecordMetadata);
    }

    private ProducerRecord<String, String> message(String key, String payload, Map<String, String> headers) {
        ProducerRecord<String, String> message = new ProducerRecord<>(topic, key, payload);
        headers.forEach((name, value) -> message.headers().add(name, value.getBytes(StandardCharsets.UTF_8)));
        return message;
    }
}
