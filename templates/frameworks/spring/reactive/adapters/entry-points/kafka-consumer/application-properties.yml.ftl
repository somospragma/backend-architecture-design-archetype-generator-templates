spring:
  kafka:
    bootstrap-servers: localhost:9092
    consumer:
      auto-offset-reset: earliest
      max-poll-records: 100

kafka:
  consumers:
    ${adapterName?lower_case}:
      topic: ${adapterName?lower_case}
      group-id: ${adapterName?lower_case}-group
      # Messages that cannot be processed. Create it with the other topics
      dlt-topic: ${adapterName?lower_case}-dlt
      # Longest time for one attempt: a message that never ends would stop the consumer
      timeout: 30s
      retry:
        max-attempts: 3
        first-backoff: 1s
        max-backoff: 10s
