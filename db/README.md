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

Antes de `docker compose up`, define `MYSQL_ROOT_PASSWORD` y `MYSQL_APP_PASSWORD` en el entorno local. La segunda debe ser alfanumérica. `MYSQL_APP_USER` solo admite `custodio` y usa ese valor por defecto. Configura Java con la cuenta de aplicación. Al inicializar un volumen nuevo, `crear-custodio.sh` crea la cuenta y aplica `permisos.sql`: lectura del caso, inserción en las siete tablas de escritura y actualización solo de `cadena_cabeza`. En un volumen anterior, el administrador debe rotar las claves y retirar los privilegios antiguos: el entrypoint no repite la inicialización.
