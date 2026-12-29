spring:
  kafka:
    bootstrap-servers: localhost:9092
    consumer:
      auto-offset-reset: earliest
      # All of them must be processed in less than max.poll.interval.ms (5 minutes)
      max-poll-records: 100

kafka:
  consumers:
    ${adapterName?lower_case}:
      topic: ${adapterName?lower_case}
      group-id: ${adapterName?lower_case}-group
      # Messages that cannot be processed. Create it with the other topics
      dlt-topic: ${adapterName?lower_case}-dlt
      # Threads of this instance. More than the partitions of the topic would be idle
      concurrency: 3
      retry:
        max-attempts: 3
        first-backoff: 1s
        max-backoff: 10s
