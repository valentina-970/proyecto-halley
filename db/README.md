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
```

## Correcciones y versión

Una `correccion` nunca modifica la evidencia. Guarda `fuente_id`, `segundos` y `desde_ordinal`: el desfase solo se aplica a la evidencia cuyo `ordinal` es mayor o igual que `desde_ordinal`. La vista `evento_efectivo` calcula `ts_efectivo` con esa regla; la columna `ts_corregido` se conserva para los consumidores anteriores. El snapshot histórico de una consulta debe limitar las correcciones a la versión consultada.

## Permisos

`usuarios.sql` crea el usuario `custodio` y `permisos.sql` aplica los `GRANT`: `SELECT` sobre todo el caso, `INSERT` solo en `evidencia`, `evento`, `problema`, `correccion`, `investigador`, `consulta` y `respuesta`, y `UPDATE` solo sobre `cadena_cabeza`. La clave de ejemplo de `usuarios.sql` es local; en un entorno real se inyecta desde el arranque y no se versiona.