-- Esquema de Halley-7 (MySQL 8, InnoDB, utf8mb4). Horas en UTC.
USE halley7;
ALTER DATABASE halley7 CHARACTER SET utf8mb4 COLLATE utf8mb4_bin;

-- Mapa y personal (semillas, no cambian durante la noche)
CREATE TABLE modulo (
  codigo VARCHAR(8) PRIMARY KEY,
  nombre VARCHAR(40) NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE puerta (
  codigo VARCHAR(4) PRIMARY KEY,
  modulo_1 VARCHAR(8) NOT NULL,
  modulo_2 VARCHAR(8) NOT NULL,
  lector BOOLEAN NOT NULL,
  FOREIGN KEY (modulo_1) REFERENCES modulo (codigo),
  FOREIGN KEY (modulo_2) REFERENCES modulo (codigo)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE persona (
  tarjeta VARCHAR(8) PRIMARY KEY,
  nombre VARCHAR(60) NOT NULL,
  cargo VARCHAR(60) NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE acceso (
  tarjeta VARCHAR(8) NOT NULL,
  puerta VARCHAR(4) NOT NULL,
  PRIMARY KEY (tarjeta, puerta),
  FOREIGN KEY (tarjeta) REFERENCES persona (tarjeta),
  FOREIGN KEY (puerta) REFERENCES puerta (codigo)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE alias_persona (
  alias VARCHAR(40) NOT NULL,
  tarjeta VARCHAR(8) NOT NULL,
  PRIMARY KEY (alias, tarjeta),
  FOREIGN KEY (tarjeta) REFERENCES persona (tarjeta)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE fuente (
  id SMALLINT PRIMARY KEY,
  nombre VARCHAR(20) NOT NULL UNIQUE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Cadena de custodia: una sola fila con el último eslabón. Bloquearla serializa las escrituras.
CREATE TABLE cadena_cabeza (
  id TINYINT PRIMARY KEY,
  ultimo_orden BIGINT NOT NULL,
  ultimo_hash CHAR(64) NOT NULL,
  CHECK (id = 1)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Evidencia cruda: solo inserción. orden = posición en la cadena (la versión).
CREATE TABLE evidencia (
  orden BIGINT PRIMARY KEY,
  id VARCHAR(40) NOT NULL UNIQUE,
  fuente_id SMALLINT NOT NULL,
  ordinal INT NOT NULL,
  clave VARCHAR(80) NOT NULL UNIQUE,
  crudo TEXT NOT NULL,
  hash_previo CHAR(64) NOT NULL,
  hash CHAR(64) NOT NULL,
  recibida_en DATETIME(3) NOT NULL,
  UNIQUE (fuente_id, ordinal),
  FOREIGN KEY (fuente_id) REFERENCES fuente (id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE evento (
  id VARCHAR(40) PRIMARY KEY,
  evidencia_id VARCHAR(40) NOT NULL,
  ts DATETIME(3) NOT NULL,
  tipo VARCHAR(30) NOT NULL,
  json JSON NOT NULL,
  FOREIGN KEY (evidencia_id) REFERENCES evidencia (id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE problema (
  id VARCHAR(40) PRIMARY KEY,
  evidencia_id VARCHAR(40) NOT NULL,
  tipo VARCHAR(20) NOT NULL,
  motivo TEXT NOT NULL,
  usado BOOLEAN NOT NULL,
  FOREIGN KEY (evidencia_id) REFERENCES evidencia (id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Correcciones: registros nuevos en la misma cadena; nunca tocan la evidencia.
CREATE TABLE correccion (
  orden BIGINT PRIMARY KEY,
  id VARCHAR(20) NOT NULL UNIQUE,
  tipo VARCHAR(20) NOT NULL,
  fuente_id SMALLINT NOT NULL,
  segundos INT NOT NULL,
  -- Un desfase solo afecta a la evidencia desde este ordinal en adelante.
  desde_ordinal INT NOT NULL DEFAULT 0,
  motivo TEXT NOT NULL,
  investigador VARCHAR(40) NOT NULL,
  creada_en DATETIME(3) NOT NULL,
  hash_previo CHAR(64) NOT NULL,
  hash CHAR(64) NOT NULL,
  FOREIGN KEY (fuente_id) REFERENCES fuente (id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE investigador (
  nombre VARCHAR(40) PRIMARY KEY
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE consulta (
  id VARCHAR(20) PRIMARY KEY,
  investigador VARCHAR(40) NOT NULL,
  version BIGINT NOT NULL,
  modo ENUM('original', 'corregida') NOT NULL,
  pregunta JSON NOT NULL,
  creada_en DATETIME(3) NOT NULL,
  FOREIGN KEY (investigador) REFERENCES investigador (nombre)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE respuesta (
  consulta_id VARCHAR(20) PRIMARY KEY,
  resultado VARCHAR(12) NOT NULL,
  json JSON NOT NULL,
  evidencias JSON NOT NULL,
  hash CHAR(64) NOT NULL,
  FOREIGN KEY (consulta_id) REFERENCES consulta (id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE suscripcion (
  id VARCHAR(20) PRIMARY KEY,
  investigador VARCHAR(40) NOT NULL,
  modo ENUM('original', 'corregida') NOT NULL,
  pregunta JSON NOT NULL,
  creada_en DATETIME(3) NOT NULL,
  FOREIGN KEY (investigador) REFERENCES investigador (nombre)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE alerta (
  id BIGINT PRIMARY KEY AUTO_INCREMENT,
  suscripcion_id VARCHAR(20) NOT NULL,
  version BIGINT NOT NULL,
  antes VARCHAR(12) NOT NULL,
  ahora VARCHAR(12) NOT NULL,
  enviada_en DATETIME(3) NOT NULL,
  FOREIGN KEY (suscripcion_id) REFERENCES suscripcion (id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Inmutabilidad: ninguna fila de estas tablas se puede cambiar ni borrar, ni siquiera como root.
DELIMITER //
CREATE TRIGGER evidencia_sin_update BEFORE UPDATE ON evidencia FOR EACH ROW
SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'La evidencia es inmutable'//
CREATE TRIGGER evidencia_sin_delete BEFORE DELETE ON evidencia FOR EACH ROW
SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'La evidencia es inmutable'//
CREATE TRIGGER evento_sin_update BEFORE UPDATE ON evento FOR EACH ROW
SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'La evidencia es inmutable'//
CREATE TRIGGER evento_sin_delete BEFORE DELETE ON evento FOR EACH ROW
SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'La evidencia es inmutable'//
CREATE TRIGGER problema_sin_update BEFORE UPDATE ON problema FOR EACH ROW
SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'La evidencia es inmutable'//
CREATE TRIGGER problema_sin_delete BEFORE DELETE ON problema FOR EACH ROW
SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'La evidencia es inmutable'//
CREATE TRIGGER correccion_sin_update BEFORE UPDATE ON correccion FOR EACH ROW
SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'La evidencia es inmutable'//
CREATE TRIGGER correccion_sin_delete BEFORE DELETE ON correccion FOR EACH ROW
SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'La evidencia es inmutable'//
CREATE TRIGGER consulta_sin_update BEFORE UPDATE ON consulta FOR EACH ROW
SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'La evidencia es inmutable'//
CREATE TRIGGER consulta_sin_delete BEFORE DELETE ON consulta FOR EACH ROW
SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'La evidencia es inmutable'//
CREATE TRIGGER respuesta_sin_update BEFORE UPDATE ON respuesta FOR EACH ROW
SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'La evidencia es inmutable'//
CREATE TRIGGER respuesta_sin_delete BEFORE DELETE ON respuesta FOR EACH ROW
SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'La evidencia es inmutable'//
DELIMITER ;

-- Evento con la hora corregida, sin tocar el original: suma solo los desfases
-- de su fuente que alcanzan al ordinal de la evidencia (desde_ordinal <= ordinal).
CREATE VIEW evento_efectivo AS
SELECT e.id, e.evidencia_id, e.tipo, e.ts AS ts_original,
       TIMESTAMPADD(SECOND, CAST(COALESCE((
           SELECT SUM(c.segundos) FROM correccion c
           WHERE c.fuente_id = v.fuente_id
             AND c.desde_ordinal <= v.ordinal
       ), 0) AS SIGNED), e.ts) AS ts_efectivo,
       DATE_ADD(e.ts, INTERVAL CAST(COALESCE((
           SELECT SUM(c.segundos) FROM correccion c
           WHERE c.fuente_id = v.fuente_id
             AND c.desde_ordinal <= v.ordinal
       ), 0) AS SIGNED) SECOND) AS ts_corregido
FROM evento e
JOIN evidencia v ON v.id = e.evidencia_id;