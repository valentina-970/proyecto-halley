# Modelo de datos

MySQL 8 con InnoDB. Las tablas de evidencia, eventos, problemas, correcciones, consultas y respuestas son de solo inserción: los triggers rechazan cualquier `UPDATE` o `DELETE` con «La evidencia es inmutable», y el usuario `custodio` solo tiene `SELECT` e `INSERT` (más `UPDATE` sobre `cadena_cabeza`).

```mermaid
erDiagram
  modulo ||--o{ puerta : "une (modulo_1, modulo_2)"
  persona ||--o{ acceso : tiene
  puerta ||--o{ acceso : permite
  persona ||--o{ alias_persona : "se nombra como"
  fuente ||--o{ evidencia : origina
  fuente ||--o{ correccion : corrige
  evidencia ||--o{ evento : produce
  evidencia ||--o{ problema : produce
  investigador ||--o{ consulta : hace
  consulta ||--|| respuesta : recibe
  investigador ||--o{ suscripcion : sigue
  suscripcion ||--o{ alerta : dispara
  cadena_cabeza ||..|| evidencia : "último eslabón"