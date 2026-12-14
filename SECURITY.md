# Política de seguridad

## Versiones con soporte

Solo el último tag `v<major>.x.y` de cada versión mayor recibe correcciones de seguridad. El plugin lee el último tag automáticamente, así que una corrección llega a todos los proyectos nuevos sin actualizar el plugin. Si fijaste un tag con `templates.version` en `.cleanarch.yml`, actualízalo.

El plugin tiene su propia política en el [repositorio del core](https://github.com/somospragma/backend-architecture-design-archetype-generator-core/security/policy).

## Cómo reportar una vulnerabilidad

**No abras un issue público.** Repórtala de forma privada desde la pestaña [Security → Report a vulnerability](https://github.com/somospragma/backend-architecture-design-archetype-generator-templates/security/advisories/new) de este repositorio.

Sirve tanto para un fallo en las plantillas como para una configuración insegura en el código que generan. Incluye:

- El tag de templates y la versión del plugin.
- La arquitectura, el paradigma y los adaptadores con los que generaste.
- Los pasos para reproducirla y el impacto que ves.

Te confirmamos que la recibimos, la evaluamos y te contamos cómo la vamos a corregir. Cuando la corrección esté publicada en un tag, el aviso se hace público en las [advisories del repositorio](https://github.com/somospragma/backend-architecture-design-archetype-generator-templates/security/advisories), con crédito para quien la reportó si así lo quiere.

## Qué revisamos automáticamente

En cada PR y cada lunes, el CI genera un proyecto por arquitectura × paradigma y revisa sus dependencias y plugins de Gradle con OSV. Los lunes, `security-weekly.yml` además analiza el código generado (CodeQL) y busca secretos (gitleaks). Los hallazgos de dependencias aparecen en la pestaña Security; el detalle de cada análisis está en [docs/ci.md](docs/ci.md).
