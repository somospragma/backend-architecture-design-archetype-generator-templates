package ${packageName};

import org.apache.kafka.clients.consumer.ConsumerRecord;
import org.springframework.kafka.annotation.KafkaListener;
import org.springframework.stereotype.Component;

/**
 * Kafka consumer for ${adapterName}.
 *
 * <p>Each thread owns some partitions and processes their messages one after the other,
 * so the order of a partition is kept. ${adapterName}KafkaConsumerConfig says what happens with errors.
 *
 * <p>Delivery is at least once: a restart or a rebalance delivers messages again, so
 * {@link #process} must be idempotent.
 */
@Component
public class ${adapterName}KafkaConsumer {

    @KafkaListener(
            topics = "${r"${kafka.consumers."}${adapterName?lower_case}${r".topic}"}",
            groupId = "${r"${kafka.consumers."}${adapterName?lower_case}${r".group-id}"}",
            concurrency = "${r"${kafka.consumers."}${adapterName?lower_case}${r".concurrency:3}"}",
            containerPostProcessor = "${adapterName?uncap_first}KafkaErrorHandling")
    public void receive(ConsumerRecord<String, String> message) {
        process(message);
    }

    /**
     * Processes one message. Let errors out: the message is retried and, when the attempts
     * run out, it goes to the dead letter topic. A caught error counts as a success.
     */
    protected void process(ConsumerRecord<String, String> message) {
        // TODO: read message.value() and call the use case<#if useCaseName?has_content> (${useCaseName})</#if>.
        // Until then every message goes to the dead letter topic, so none is lost.
        throw new UnsupportedOperationException("${adapterName}KafkaConsumer.process is not implemented");
    }
}
