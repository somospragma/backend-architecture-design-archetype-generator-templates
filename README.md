# Backend Architecture Design - Archetype Generator Templates

Este repositorio contiene los templates de Freemarker utilizados por el generador de arquetipos de arquitectura limpia.

## 📁 Estructura del Repositorio

```
templates/
├── adapters/                   # ⚠️ SYMLINKS (atajos de compatibilidad)
│   ├── mongodb -> ../frameworks/spring/reactive/adapters/driven-adapters/mongodb
│   ├── redis -> ../frameworks/spring/reactive/adapters/driven-adapters/redis
│   └── rest -> ../frameworks/spring/reactive/adapters/entry-points/rest
│
├── architectures/              # Definiciones de arquitecturas (estructura de carpetas)
│   ├── hexagonal-single/      # Arquitectura hexagonal en un módulo
│   ├── hexagonal-multi/       # Arquitectura hexagonal multi-módulo (3 módulos)
│   ├── hexagonal-multi-granular/  # Arquitectura hexagonal granular (6+ módulos)
│   └── onion-single/          # Arquitectura onion en un módulo
│
└── frameworks/                 # 🎯 TEMPLATES REALES (por framework y paradigma)
    ├── spring/
    │   ├── reactive/          # Spring WebFlux (reactivo)
    │   │   ├── project/       # Templates de proyecto base
    │   │   ├── domain/        # Templates de entidades de dominio
    │   │   ├── usecase/       # Templates de casos de uso
    │   │   └── adapters/
    │   │       ├── entry-points/    # Adaptadores de entrada
    │   │       │   ├── rest/        # REST API con WebFlux
    │   │       │   └── index.json
    │   │       └── driven-adapters/ # Adaptadores de salida
    │   │           ├── generic/     # Templates genéricos (Mapper, Entity)
    │   │           ├── mongodb/     # MongoDB con Spring Data Reactive
    │   │           ├── postgresql/  # PostgreSQL con R2DBC
    │   │           ├── redis/       # Redis con Lettuce Reactive
    │   │           └── index.json
    │   │
    │   └── imperative/        # Spring MVC (imperativo) - 🚧 En desarrollo
    │
    └── quarkus/               # Quarkus - 🔜 Planeado
        ├── reactive/          # Quarkus Reactive con Mutiny
        └── imperative/        # Quarkus Imperative
```

### ⚠️ Importante: Symlinks en `templates/adapters/`

La carpeta `templates/adapters/` contiene **enlaces simbólicos (symlinks)** que apuntan a los templates reales en `templates/frameworks/`. Estos symlinks sirven para:

- **Retrocompatibilidad**: Código legacy que busca en `templates/adapters/`
- **Acceso rápido**: Rutas más cortas durante desarrollo
- **Comportamiento por defecto**: Cuando no se especifica framework/paradigma

**Los templates reales están en:** `templates/frameworks/{framework}/{paradigm}/adapters/`

**Verificar symlinks:**
```bash
# Ver que son symlinks (la 'l' al inicio indica link)
ls -la templates/adapters/
# lrwxr-xr-x ... mongodb -> ../frameworks/spring/reactive/adapters/driven-adapters/mongodb

# Ver a dónde apunta un symlink
readlink templates/adapters/mongodb
# ../frameworks/spring/reactive/adapters/driven-adapters/mongodb
```

## 🎯 Nomenclatura Correcta

Este proyecto utiliza la nomenclatura estándar de Clean Architecture:

- ✅ **entry-points**: Adaptadores de entrada (REST, Kafka Consumer, etc.)
- ✅ **driven-adapters**: Adaptadores de salida (Redis, DynamoDB, Kafka Producer, etc.)

❌ **NO usar**: `adapter.in`, `adapter.out`, `input`, `output`

## 📦 Estructura de un Adaptador

Cada adaptador debe contener:

```
adaptador/
├── Adapter.java.ftl          # Implementación principal
├── Config.java.ftl           # Configuración (opcional)
├── Test.java.ftl             # Tests unitarios
└── metadata.yml              # Metadata del adaptador
```

### Ejemplo de metadata.yml

```yaml
name: redis
displayName: Redis Cache
description: Adaptador de caché con Redis
framework: spring
paradigm: reactive
type: driven-adapter  # o entry-point
version: 1.0.0
author: Pragma Team

parameters:
  required:
    - name: name
      type: string
      description: Nombre del adaptador
  optional:
    - name: ttl
      type: integer
      default: 3600

dependencies:
  gradle:
    - groupId: org.springframework.boot
      artifactId: spring-boot-starter-data-redis-reactive

files:
  - name: Adapter.java.ftl
    output: "{adapterName}RedisAdapter.java"
```

## 🚀 Uso

Los templates son descargados automáticamente por el plugin desde este repositorio.

### Modo Producción (default)
```yaml
templates:
  repository: https://github.com/somospragma/backend-architecture-design-archetype-generator-templates
  branch: main
  cache: true
```

### Modo Developer
```yaml
templates:
  mode: developer
  localPath: /ruta/local/templates
  cache: false
```

## 🧩 Dominio DDD

Desde el plugin 1.2.0, `generateEntity` genera un agregado con las plantillas de `templates/common/domain/ddd/`:

| Plantilla | Genera |
|---|---|
| `AggregateRoot`, `DomainEvent`, `DomainException` | El núcleo compartido, en `domain.model.shared` |
| `Aggregate.java.ftl` | La raíz del agregado, en `domain.model.<contexto>.<agregado>` |
| `CreatedEvent.java.ftl` | El evento de creación del agregado |
| `ValueObject.java.ftl` | Un value object (`generateValueObject`) |
| `DomainEventRecord.java.ftl` | Un evento de dominio (`generateDomainEvent`) |

`common/tests/architecture/DddRulesTest.java.ftl` verifica las reglas DDD en cada arquitectura. Solo aplica a los subpaquetes de `domain.model`, así que los proyectos con entidades anteriores a 1.2.0 no se ven afectados.

**En un adaptador nuevo:** si un test construye el modelo de dominio, usa el agregado cuando `aggregate` es `true`:

```
<#if aggregate!false>new ${entityName}(${sampleId}<#list aggregateFields as f>, ${f.defaultValue}</#list>)<#else>new ${entityName}()</#if>
```

`modelPackage` ya apunta al paquete del agregado, y los mappers MapStruct lo reconstruyen por su constructor público.

El diseño completo (DDD, BIAN e ISO 20022) está en el [repositorio core](https://github.com/somospragma/backend-architecture-design-archetype-generator-core/blob/main/docs/design/ddd-bian-iso20022.md).

## 🏦 Estándares opcionales

DDD va siempre; los estándares (ISO 20022, BIAN) son opcionales e independientes entre sí. Desde el plugin 1.3.0 cada uno vive en `templates/standards/<nombre>/` y se ofrece si está en `templates/standards/index.yml`. Disponible: `iso20022` ([guía](https://github.com/somospragma/backend-architecture-design-archetype-generator-core/blob/main/docs/iso20022.md)). BIAN llega en la siguiente fase del [diseño](https://github.com/somospragma/backend-architecture-design-archetype-generator-core/blob/main/docs/design/ddd-bian-iso20022.md).

El catálogo de BIAN v14 ya está en `templates/standards/bian/catalog/`: un `index.yml` con los 258 service domains y un archivo por cada uno, con sus agregados, operaciones, rutas y tipos ISO 20022. Ningún comando del plugin lo usa todavía. No se edita a mano: lo genera `python3 scripts/bian/build-catalog.py` (necesita PyYAML) a partir de las especificaciones oficiales, fijadas a un commit. Con `--check` solo comprueba que esté al día. 16 service domains no publican operaciones y tres (`FiduciaryAgreement`, `InteractiveHelp`, `PartyAssetDirectory`) no tienen control record.

Un estándar se define en su `standard.yml`:

```yaml
files:
  - source: domain/Iban.java.ftl      # relativo a standards/<nombre>/
    layer: domain                     # domain, infrastructure o test
    package: shared                   # opcional, debajo del paquete de la capa
dependencies:
  - layer: infrastructure             # infrastructure o test, nunca domain
    group: com.example
    artifact: messages
    versionRef: messages              # alias de versions.yml; sin él, la versión la da un BOM
    excludeGroups: [com.other]        # opcional: grupos transitivos que no se quieren
```

Los value objects que deban usar los agregados van directamente en `shared`: `DddRulesTest` no les permite usar un paquete dentro de él.

El plugin ubica cada capa según la arquitectura del proyecto:

| Capa | Paquete | Módulo |
|---|---|---|
| `domain` | El del modelo (`domain.model`) | El del modelo de dominio |
| `infrastructure` | `<base>.infrastructure.standards` | El de la aplicación; en `hexagonal-multi-granular`, `infrastructure/helpers` |
| `test` | `<base>` | Las pruebas del módulo de la aplicación |

Las plantillas reciben las variables del proyecto más `packageName` (el paquete del archivo), `modelPackage`, `infrastructurePackage` y `standards` (los estándares activos). Las plantillas del proyecto base también reciben `standards`; con un plugin anterior a 1.3.0 no existe, así que léelo con un valor por defecto: `<#if (standards![])?seq_contains("iso20022")>`.

## 🤝 Contribuir

### Agregar un Nuevo Adaptador

Para agregar un nuevo adaptador, sigue estos pasos:

#### 1. Crear la Estructura de Templates

```bash
# Crear carpeta en la ubicación correcta (frameworks, NO en adapters)
mkdir -p templates/frameworks/spring/reactive/adapters/driven-adapters/postgresql

# Navegar a la carpeta
cd templates/frameworks/spring/reactive/adapters/driven-adapters/postgresql
```

#### 2. Crear los Templates (.ftl)

Crea los archivos necesarios:
- `Adapter.java.ftl` - Implementación principal
- `Entity.java.ftl` - Entidad de datos
- `Config.java.ftl` - Configuración (opcional)
- `Repository.java.ftl` - Repositorio (si aplica)
- `Test.java.ftl` - Tests unitarios
- `metadata.yml` - Metadata del adaptador
- `application-properties.yml.ftl` - Propiedades de configuración

#### 3. Crear metadata.yml

```yaml
name: postgresql
displayName: PostgreSQL R2DBC
description: Adaptador reactivo para PostgreSQL con R2DBC
framework: spring
paradigm: reactive
type: driven-adapter
version: 1.0.0

dependencies:
  gradle:
    - groupId: org.springframework.boot
      artifactId: spring-boot-starter-data-r2dbc
    - groupId: org.postgresql
      artifactId: r2dbc-postgresql

files:
  - name: Adapter.java.ftl
    output: "{entityName}RepositoryAdapter.java"
  - name: Entity.java.ftl
    output: "{entityName}Entity.java"
```

#### 4. (Opcional) Crear Symlink para Acceso Rápido

```bash
# Navegar a la carpeta de symlinks
cd templates/adapters/

# Crear el symlink
ln -s ../frameworks/spring/reactive/adapters/driven-adapters/postgresql postgresql

# Verificar que se creó correctamente
ls -la postgresql
# Debe mostrar: postgresql -> ../frameworks/spring/reactive/adapters/driven-adapters/postgresql

# Verificar a dónde apunta
readlink postgresql
# Debe mostrar: ../frameworks/spring/reactive/adapters/driven-adapters/postgresql
```

#### 5. Actualizar index.json

Agrega el nuevo adaptador al archivo `index.json`:

```json
{
  "adapters": [
    {
      "type": "redis",
      "name": "Redis Cache",
      "description": "Reactive Redis adapter for caching"
    },
    {
      "type": "postgresql",
      "name": "PostgreSQL R2DBC",
      "description": "Reactive PostgreSQL adapter with R2DBC"
    }
  ]
}
```

#### 6. Probar Localmente

```bash
# En el proyecto core, configurar modo developer
# Editar .cleanarch.yml:
templates:
  mode: developer
  localPath: /ruta/absoluta/a/templates
  cache: false

# Generar el adaptador
./gradlew generateOutputAdapter \
  --name=UserRepository \
  --entity=User \
  --type=postgresql \
  --packageName=com.test.infrastructure.driven-adapters.postgresql

# Verificar que se generó correctamente
ls -la src/main/java/com/test/infrastructure/driven-adapters/postgresql/
```

#### 7. Crear Pull Request

Una vez probado localmente:
1. Commit de los cambios
2. Push a tu fork
3. Crear Pull Request con descripción detallada

### 🔗 Trabajar con Symlinks

#### ¿Qué son los Symlinks?

Los symlinks (enlaces simbólicos) son atajos que apuntan a archivos o carpetas en otra ubicación. En este proyecto, `templates/adapters/` contiene symlinks a los templates reales en `templates/frameworks/`.

#### Crear un Symlink

```bash
# Sintaxis: ln -s <destino> <nombre_del_link>

# Ejemplo: crear symlink para mongodb
cd templates/adapters/
ln -s ../frameworks/spring/reactive/adapters/driven-adapters/mongodb mongodb
```

#### Verificar Symlinks

```bash
# Ver si es un symlink (la 'l' al inicio indica link)
ls -la templates/adapters/mongodb
# lrwxr-xr-x ... mongodb -> ../frameworks/spring/reactive/adapters/driven-adapters/mongodb

# Ver a dónde apunta
readlink templates/adapters/mongodb
# ../frameworks/spring/reactive/adapters/driven-adapters/mongodb

# Seguir el symlink y ver los archivos reales
ls -la templates/adapters/mongodb/
# Muestra los archivos en la carpeta de destino
```

#### Eliminar un Symlink

```bash
# Eliminar el symlink (NO elimina los archivos de destino)
rm templates/adapters/mongodb

# Los archivos reales permanecen seguros en:
# templates/frameworks/spring/reactive/adapters/driven-adapters/mongodb/
```

#### Consideraciones Cross-Platform

**macOS/Linux:**
- Symlinks funcionan nativamente
- Usar comando: `ln -s <destino> <nombre>`

**Windows:**
- Requiere permisos de administrador o Developer Mode habilitado
- Usar comando: `mklink /D <nombre> <destino>`
- Git en Windows maneja symlinks si `core.symlinks=true`

**Git:**
- Git almacena symlinks como archivos especiales
- Al clonar, Git recrea los symlinks automáticamente
- Asegurar `core.symlinks=true` en configuración de Git

#### Mejores Prácticas con Symlinks

**✅ HACER:**
- Crear templates reales en `frameworks/{framework}/{paradigm}/`
- Usar rutas relativas en symlinks (ej: `../frameworks/...`)
- Crear symlinks para adaptadores comúnmente usados
- Documentar symlinks en README

**❌ NO HACER:**
- Crear templates directamente en `adapters/`
- Usar rutas absolutas en symlinks (rompe portabilidad)
- Crear symlinks circulares (A → B → A)
- Commitear symlinks rotos

### Agregar Soporte para Nuevo Framework

Cuando agregues soporte para un nuevo framework (ej: Spring Imperative):

```bash
# 1. Crear estructura
mkdir -p templates/frameworks/spring/imperative/adapters/driven-adapters/mongodb

# 2. Copiar y modificar templates
# Copiar desde reactive/ y modificar para eliminar Mono/Flux

# 3. NO crear symlinks en adapters/ todavía
# Los symlinks actuales apuntan a reactive, déjalos así

# 4. El generador debe resolver templates basándose en paradigm:
# - paradigm=reactive → frameworks/spring/reactive/...
# - paradigm=imperative → frameworks/spring/imperative/...
```

Ver [CONTRIBUTING.md](CONTRIBUTING.md) para más detalles.

## 📋 Adaptadores Disponibles

### Spring Reactive (WebFlux)

#### Entry Points (Adaptadores de Entrada)
| Adaptador | Estado | Descripción |
|-----------|--------|-------------|
| **REST API** | ✅ Disponible | Controladores REST con WebFlux (Handler + Router funcional) |
| **GraphQL** | ✅ Disponible | API GraphQL con Spring for GraphQL (queries, mutations, subscriptions) |
| **gRPC** | ✅ Disponible | Servicios gRPC con ReactorStub para alto rendimiento |
| **SQS Consumer** | ✅ Disponible | Consumidor de mensajes SQS con Spring Cloud AWS: borra el mensaje solo cuando termina de procesarlo |
| **Kafka Consumer** | ✅ Disponible | Consumidor por lotes con Spring for Apache Kafka: orden por partición, reintentos y DLT |
| **Scheduled** | ✅ Disponible | Tareas programadas con Spring Scheduling |

#### Driven Adapters (Adaptadores de Salida)
| Adaptador | Estado | Descripción |
|-----------|--------|-------------|
| **MongoDB** | ✅ Disponible | Base de datos NoSQL con Spring Data MongoDB Reactive |
| **PostgreSQL** | ✅ Disponible | Base de datos relacional con R2DBC |
| **Redis** | ✅ Disponible | Cache con Spring Data Redis Reactive + Lettuce |
| **HTTP Client** | ✅ Disponible | Cliente HTTP con WebClient |
| **DynamoDB** | ✅ Disponible | Base de datos NoSQL de AWS con DynamoDbAsyncClient |
| **SQS Producer** | ✅ Disponible | Productor de mensajes SQS con SqsAsyncClient |
| **Kafka Producer** | ✅ Disponible | Productor con `KafkaTemplate` envuelto en `Mono` |

#### Cómo funciona el consumidor de Kafka

Usa Spring for Apache Kafka, no Reactor Kafka, que ya no se mantiene. El `@KafkaListener` recibe un lote y devuelve un solo `Mono`:

- **Orden:** los mensajes de una partición se procesan uno tras otro, y las particiones, en paralelo.
- **Confirmación:** el lote se confirma cuando termina el `Mono`. Hasta entonces no llegan más mensajes.
- **Errores:** cada mensaje se reintenta y, si no se puede procesar, va al topic `dlt-topic` con el error en las cabeceras. `isRetryable` decide qué errores no se reintentan.
- **Sin pérdidas:** si el `Mono` termina en error, Spring Kafka confirma el lote de todos modos. Por eso, si la DLT no está disponible, el consumidor insiste y se queda detenido en vez de seguir. Crea ese topic junto con los demás.
- **Tiempo límite:** `timeout` corta un intento que no termina. Sin él, el consumidor se quedaría parado sin que Kafka lo notara.
- **Repetidos:** la entrega es "al menos una vez". Un reinicio o un rebalanceo repite el lote, así que `process` tiene que ser idempotente.
- **Lotes:** un mensaje lento retrasa la confirmación de todo su lote. Si te pasa, baja `spring.kafka.consumer.max-poll-records`.

### Spring Imperative (MVC)

#### Entry Points (Adaptadores de Entrada)
| Adaptador | Estado | Descripción |
|-----------|--------|-------------|
| **REST API** | ✅ Disponible | Controladores REST con Spring MVC (@RestController) |
| **GraphQL** | ✅ Disponible | API GraphQL con Spring for GraphQL (síncrono) |
| **gRPC** | ✅ Disponible | Servicios gRPC con BlockingStub |
| **SQS Consumer** | ✅ Disponible | Consumidor de mensajes SQS síncrono |
| **Kafka Consumer** | ✅ Disponible | Consumidor con Spring for Apache Kafka: orden por partición, reintentos y DLT |
| **Scheduled** | ✅ Disponible | Tareas programadas con Spring Scheduling |

#### Driven Adapters (Adaptadores de Salida)
| Adaptador | Estado | Descripción |
|-----------|--------|-------------|
| **MongoDB** | ✅ Disponible | Base de datos NoSQL con Spring Data MongoDB |
| **PostgreSQL** | ✅ Disponible | Base de datos relacional con JPA/Hibernate |
| **Redis** | ✅ Disponible | Cache con Spring Data Redis + RedisTemplate |
| **HTTP Client** | ✅ Disponible | Cliente HTTP con RestClient (Spring 6.1+) |
| **DynamoDB** | ✅ Disponible | Base de datos NoSQL de AWS con DynamoDbClient |
| **SQS Producer** | ✅ Disponible | Productor de mensajes SQS con SqsClient |
| **Kafka Producer** | ✅ Disponible | Productor con `KafkaTemplate` que espera la confirmación del broker |

#### Cómo funcionan los adaptadores imperativos de Kafka

El `@KafkaListener` recibe un mensaje cada vez. De los errores se encarga Spring Kafka (`DefaultErrorHandler`), configurado en la clase `...KafkaConsumerConfig` de cada consumidor:

- **Orden:** cada hilo atiende sus particiones y procesa sus mensajes uno tras otro. `concurrency` es el número de hilos; los que superen las particiones del topic quedan sin trabajo.
- **Errores:** deja salir la excepción de `process`. El mensaje se reintenta sin dejar pasar al siguiente y, si se agotan los intentos, va al topic `dlt-topic` con el error en las cabeceras. `addNotRetryableExceptions` decide qué errores no se reintentan.
- **Sin pérdidas:** si la DLT no está disponible, el mensaje no se confirma y vuelve a empezar. Crea ese topic junto con los demás.
- **Varios consumidores:** cada uno tiene sus reintentos y su DLT. No declares un `DefaultErrorHandler` como bean: Spring Boot lo aplicaría a todos los consumidores o, si hay dos, a ninguno.
- **Mensajes lentos:** un lote (`max-poll-records`) que tarda más de `max.poll.interval.ms`, 5 minutos, provoca un rebalanceo y se repite. Si te pasa, baja `max-poll-records`.
- **Repetidos:** la entrega es "al menos una vez", así que `process` tiene que ser idempotente.
- **Productor:** `send` vuelve cuando el broker confirma y, si no puede, lanza `KafkaException`. Con el broker caído espera como mucho lo que digan `max.block.ms` y `delivery.timeout.ms`.

### Quarkus Reactive (Mutiny)

| Adaptador | Estado | Descripción |
|-----------|--------|-------------|
| **Todos** | 🔜 Planeado Q3 2026 | Adaptadores con Uni/Multi de Mutiny |

### Quarkus Imperative

| Adaptador | Estado | Descripción |
|-----------|--------|-------------|
| **Todos** | 🔜 Planeado Q4 2026 | Adaptadores síncronos para Quarkus |

**Leyenda:**
- ✅ Disponible y probado
- 🚧 En desarrollo activo
- 🔜 Planeado para futuras versiones

### Roadmap

**Q1-Q2 2026** (Completado)
- ✅ REST API (Spring Reactive)
- ✅ Redis (Spring Reactive)
- ✅ MongoDB (Spring Reactive)
- ✅ PostgreSQL (Spring Reactive)
- ✅ HTTP Client (Spring Reactive)
- ✅ DynamoDB (Spring Reactive)
- ✅ SQS Producer/Consumer (Spring Reactive)
- ✅ GraphQL (Spring Reactive)
- ✅ gRPC (Spring Reactive)
- ✅ Scheduled (Spring Reactive)
- ✅ REST API (Spring Imperative)
- ✅ Redis (Spring Imperative)
- ✅ MongoDB (Spring Imperative)
- ✅ PostgreSQL (Spring Imperative)
- ✅ HTTP Client (Spring Imperative)
- ✅ DynamoDB (Spring Imperative)
- ✅ SQS Producer/Consumer (Spring Imperative)
- ✅ GraphQL (Spring Imperative)
- ✅ gRPC (Spring Imperative)
- ✅ Scheduled (Spring Imperative)

**Q3 2026**
- ✅ Kafka Producer/Consumer (Spring Reactive)
- ✅ Kafka Producer/Consumer (Spring Imperative)
- 🔜 WebSocket (Spring Reactive + Imperative)
- 🔜 Quarkus Reactive (todos los adaptadores)

**Q4 2026**
- 🔜 RabbitMQ (Spring Reactive + Imperative)
- 🔜 MySQL (Spring Reactive + Imperative)
- 🔜 Quarkus Imperative (todos los adaptadores)


## 📄 Licencia

Este proyecto está licenciado bajo la **Apache License 2.0** - ver el archivo [LICENSE](LICENSE) para más detalles.

```
Copyright 2025 Pragma S.A. and Contributors

Licensed under the Apache License, Version 2.0 (the "License");
you may not use this file except in compliance with the License.
You may obtain a copy of the License at

    http://www.apache.org/licenses/LICENSE-2.0
```

### ¿Qué puedes hacer con este proyecto?

- ✅ Usar en proyectos personales y comerciales
- ✅ Modificar y crear obras derivadas
- ✅ Distribuir copias originales o modificadas
- ✅ Hacer fork y evolucionar el proyecto
- ✅ Usar en tu empresa sin restricciones

### ¿Qué debes hacer?

- 📋 Mantener los avisos de copyright y licencia
- 📋 Incluir el archivo [NOTICE](NOTICE) en distribuciones
- 📋 Documentar cambios significativos realizados
- 📋 Dar atribución al proyecto original

Ver [NOTICE](NOTICE) para información de atribución.
