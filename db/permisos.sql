-- Permisos del Custodio. El script de inicialización crea primero la cuenta.
-- Solo lectura del caso, insercion en las tablas que escribe Java y
-- actualizacion de la cabeza de la cadena. Nada de DELETE ni UPDATE general.
USE halley7;

GRANT SELECT ON halley7.* TO 'custodio'@'%';
GRANT UPDATE ON halley7.cadena_cabeza TO 'custodio'@'%';

GRANT INSERT ON halley7.evidencia TO 'custodio'@'%';
GRANT INSERT ON halley7.evento TO 'custodio'@'%';
GRANT INSERT ON halley7.problema TO 'custodio'@'%';
GRANT INSERT ON halley7.correccion TO 'custodio'@'%';
GRANT INSERT ON halley7.investigador TO 'custodio'@'%';
GRANT INSERT ON halley7.consulta TO 'custodio'@'%';
GRANT INSERT ON halley7.respuesta TO 'custodio'@'%';

FLUSH PRIVILEGES;
