spring:
  kafka:
    bootstrap-servers: localhost:9092
    producer:
      acks: all

kafka:
  producers:
    ${adapterName?lower_case}:
      topic: ${adapterName?lower_case}
