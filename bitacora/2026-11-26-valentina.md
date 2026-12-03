# 2026-11-26 · Valentina

## Comunicación entre los cuatro servicios

- **Problema.** Haskell, Prolog, Java y Elixir corren como procesos separados y deben intercambiar eventos, snapshots y respuestas.
- **Alternativas.** (1) HTTP con cuerpos JSON. (2) Sockets TCP con un JSON por línea (descartada: habría que escribir el protocolo de mensajes, los timeouts y el manejo de errores en cuatro lenguajes).
- **Decisión.** HTTP + JSON con los puertos 8080 a 8083 y el contrato de `contrato/README.md`. Los cuatro lenguajes traen servidor y cliente HTTP, y un servicio caído se ve como un error de conexión.
- **Prueba.** Los ejemplos de `contrato/ejemplos/` se validan con `python -m json.tool` o en cualquier visor JSON; cada servicio se prueba primero contra ellos.

## Base de datos para la cadena de custodia

- **Problema.** La evidencia no se puede alterar y toda respuesta pasada se debe poder reconstruir.
- **Alternativas.** (1) MySQL 8 con InnoDB. (2) SQLite (descartada: un solo archivo sin usuarios ni permisos, así que no se puede impedir que el Custodio haga `UPDATE`). (3) MongoDB (descartada: sin claves foráneas ni triggers que rechacen cambios).
- **Decisión.** MySQL 8 en Docker: claves foráneas, transacciones, triggers `BEFORE UPDATE` y `BEFORE DELETE` que lanzan `SIGNAL SQLSTATE '45000'`, y un usuario `custodio` sin `UPDATE` ni `DELETE`.
- **Prueba.** `db/prueba_inmutable.sql` como root termina en `ERROR 1644 (45000): La evidencia es inmutable`, y el mismo `UPDATE` como `custodio` termina en `ERROR 1142: UPDATE command denied`.
