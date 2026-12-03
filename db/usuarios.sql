-- El Custodio (Java) es el único que escribe. La clave de ejemplo es local;
-- en otros entornos se inyecta desde el arranque y no se versiona.
CREATE USER IF NOT EXISTS 'custodio'@'%' IDENTIFIED BY 'custodio';

-- Los GRANT concretos viven en db/permisos.sql, que se ejecuta después.
-- Véase también la nota de db/README.md sobre claves fuera de Git.