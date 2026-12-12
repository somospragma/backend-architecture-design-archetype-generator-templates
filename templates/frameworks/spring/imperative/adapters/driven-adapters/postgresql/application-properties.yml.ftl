# Credentials always come from the environment: never commit them.
# DB_DDL_AUTO defaults to validate; set it to update only on a local database.
spring:
  datasource:
    url: ${r"${DB_URL:jdbc:postgresql://localhost:5432/"}${projectName?lower_case}}
    username: ${r"${DB_USERNAME}"}
    password: ${r"${DB_PASSWORD}"}
    driver-class-name: org.postgresql.Driver
    hikari:
      maximum-pool-size: 10
      minimum-idle: 5
      connection-timeout: 30000
      idle-timeout: 600000
      max-lifetime: 1800000
      pool-name: ${projectName}HikariPool
  jpa:
    hibernate:
      ddl-auto: ${r"${DB_DDL_AUTO:validate}"}
    show-sql: false
