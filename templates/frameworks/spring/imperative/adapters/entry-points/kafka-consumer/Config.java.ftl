package ${configClassPackage};

import org.apache.kafka.common.TopicPartition;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.kafka.config.ContainerPostProcessor;
import org.springframework.kafka.core.KafkaTemplate;
import org.springframework.kafka.listener.AbstractMessageListenerContainer;
import org.springframework.kafka.listener.DeadLetterPublishingRecoverer;
import org.springframework.kafka.listener.DefaultErrorHandler;
import org.springframework.util.backoff.ExponentialBackOff;

import java.time.Duration;

/**
 * Retries and dead letter topic of ${adapterName}KafkaConsumer.
 */
@Configuration
public class ${adapterName}KafkaConsumerConfig {

    private static final Logger logger = LoggerFactory.getLogger(${adapterName}KafkaConsumerConfig.class);

    /**
     * Only for the listener that names this bean. Do not publish the error handler as a
     * bean: Spring Boot would apply it to every consumer, or to none if there are two.
     */
    @Bean
    public ContainerPostProcessor<String, String, AbstractMessageListenerContainer<String, String>>
            ${adapterName?uncap_first}KafkaErrorHandling(
            KafkaTemplate<String, String> kafkaTemplate,
            @Value("${r"${kafka.consumers."}${adapterName?lower_case}${r".dlt-topic}"}") String dltTopic,
            @Value("${r"${kafka.consumers."}${adapterName?lower_case}${r".retry.max-attempts:3}"}") long maxAttempts,
            @Value("${r"${kafka.consumers."}${adapterName?lower_case}${r".retry.first-backoff:1s}"}") Duration firstBackoff,
            @Value("${r"${kafka.consumers."}${adapterName?lower_case}${r".retry.max-backoff:10s}"}") Duration maxBackoff) {
        return container -> container.setCommonErrorHandler(
                errorHandler(kafkaTemplate, dltTopic, maxAttempts, firstBackoff, maxBackoff));
    }

    private static DefaultErrorHandler errorHandler(
            KafkaTemplate<String, String> kafkaTemplate,
            String dltTopic,
            long maxAttempts,
            Duration firstBackoff,
            Duration maxBackoff) {
        // If the dead letter cannot be saved, the message is not committed and starts again
        var deadLetters = new DeadLetterPublishingRecoverer(kafkaTemplate, (message, error) -> {
            logger.error("Message {}-{}@{} goes to {}",
                    message.topic(), message.partition(), message.offset(), dltTopic, error);
            // -1: Kafka chooses the partition by key, so both topics may have a different number
            return new TopicPartition(dltTopic, -1);
        });

        var backoff = new ExponentialBackOff(firstBackoff.toMillis(), 2);
        backoff.setMaxInterval(maxBackoff.toMillis());
        backoff.setMaxAttempts(maxAttempts - 1);

        var errorHandler = new DefaultErrorHandler(deadLetters, backoff);
        // Errors that a new attempt cannot fix go straight to the dead letter topic
        errorHandler.addNotRetryableExceptions(IllegalArgumentException.class, UnsupportedOperationException.class);
        return errorHandler;
    }
}
