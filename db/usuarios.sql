-- El Custodio (Java) es el único que escribe, y solo puede leer e insertar.
-- UPDATE únicamente sobre cadena_cabeza, para mover el último eslabón de la cadena.
CREATE USER IF NOT EXISTS 'custodio'@'%' IDENTIFIED BY 'custodio';
GRANT SELECT, INSERT ON halley7.* TO 'custodio'@'%';
GRANT UPDATE ON halley7.cadena_cabeza TO 'custodio'@'%';
FLUSH PRIVILEGES;