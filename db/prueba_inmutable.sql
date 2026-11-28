-- Prueba: un UPDATE y un DELETE sobre evidencia fallan aunque los haga root.
-- Se ejecuta con --force para seguir después de cada error; el ROLLBACK deja la base como estaba.
USE halley7;

START TRANSACTION;

INSERT INTO evidencia (orden, id, fuente_id, ordinal, clave, crudo, hash_previo, hash, recibida_en)
VALUES (999999, 'raw-prueba-0001', 1, 999999, 'prueba', 'linea de prueba', REPEAT('0', 64), REPEAT('1', 64), '2041-06-14 00:00:00');

UPDATE evidencia SET crudo = 'alterada' WHERE orden = 999999;
DELETE FROM evidencia WHERE orden = 999999;

SELECT crudo AS crudo_despues_de_intentar FROM evidencia WHERE orden = 999999;

ROLLBACK;

SELECT COUNT(*) AS filas_de_prueba_restantes FROM evidencia WHERE orden = 999999;