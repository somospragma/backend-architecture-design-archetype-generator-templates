spring:
  kafka:
    bootstrap-servers: localhost:9092
    producer:
      acks: all
      properties:
        # Longest wait of send() when the broker does not answer. Kafka waits 60 and 120 seconds
        max.block.ms: 10000
        request.timeout.ms: 10000
        delivery.timeout.ms: 30000

kafka:
  producers:
    ${adapterName?lower_case}:
      topic: ${adapterName?lower_case}
