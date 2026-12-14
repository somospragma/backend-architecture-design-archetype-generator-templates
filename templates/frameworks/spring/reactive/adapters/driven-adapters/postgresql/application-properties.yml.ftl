# Credentials always come from the environment: never commit them.
spring:
  r2dbc:
    url: ${r"${DB_URL:r2dbc:postgresql://localhost:5432/"}${projectName?lower_case}}
    username: ${r"${DB_USERNAME}"}
    password: ${r"${DB_PASSWORD}"}
  data:
    r2dbc:
      repositories:
        enabled: true
