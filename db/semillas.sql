-- Datos fijos de la estación: módulos, puertas (estacion.csv), personal y accesos (personal.csv)
USE halley7;

INSERT INTO modulo (codigo, nombre) VALUES
('COM', 'Comedor'), ('DOR', 'Dormitorios'), ('LAB-A', 'Laboratorio A'), ('LAB-B', 'Laboratorio B'),
('GEN', 'Generadores'), ('RAD', 'Radio'), ('ALM', 'Almacén'), ('EXT', 'Exterior');

INSERT INTO puerta (codigo, modulo_1, modulo_2, lector) VALUES
('P1', 'COM', 'DOR', FALSE), ('P2', 'DOR', 'LAB-A', TRUE), ('P3', 'LAB-A', 'LAB-B', TRUE),
('P4', 'LAB-B', 'GEN', TRUE), ('P5', 'GEN', 'RAD', TRUE), ('P6', 'RAD', 'COM', FALSE),
('P7', 'GEN', 'ALM', TRUE), ('P8', 'ALM', 'EXT', TRUE);

INSERT INTO persona (tarjeta, nombre, cargo) VALUES
('JS-01', 'Tomás Okafor', 'Jefe de estación'), ('DV-02', 'Daniel Vidal', 'Médico'),
('MR-03', 'Marta Ruiz', 'Ingeniera eléctrica'), ('LP-04', 'Lucas Petrov', 'Radiooperador'),
('AK-05', 'Aiko Kimura', 'Bióloga'), ('IV-07', 'Irene Valcárcel', 'Glacióloga');

INSERT INTO acceso (tarjeta, puerta) VALUES
('JS-01', 'P2'), ('JS-01', 'P3'), ('JS-01', 'P4'), ('JS-01', 'P5'), ('JS-01', 'P7'), ('JS-01', 'P8'),
('DV-02', 'P2'), ('DV-02', 'P3'),
('MR-03', 'P2'), ('MR-03', 'P4'), ('MR-03', 'P5'), ('MR-03', 'P7'),
('LP-04', 'P2'), ('LP-04', 'P5'), ('LP-04', 'P7'),
('AK-05', 'P2'), ('AK-05', 'P3'),
('IV-07', 'P2'), ('IV-07', 'P3'), ('IV-07', 'P4');

-- Alias: un alias con dos filas es ambiguo («doctora» puede ser Vidal o Valcárcel)
INSERT INTO alias_persona (alias, tarjeta) VALUES
('okafor', 'JS-01'), ('tomas', 'JS-01'), ('jefe', 'JS-01'),
('vidal', 'DV-02'), ('daniel', 'DV-02'), ('doc', 'DV-02'), ('doctora', 'DV-02'),
('ruiz', 'MR-03'), ('marta', 'MR-03'),
('petrov', 'LP-04'), ('lucas', 'LP-04'),
('kimura', 'AK-05'), ('aiko', 'AK-05'),
('valcarcel', 'IV-07'), ('irene', 'IV-07'), ('doc', 'IV-07'), ('doctora', 'IV-07');

INSERT INTO fuente (id, nombre) VALUES
(1, 'tarjetas'), (2, 'presencia'), (3, 'temperatura'), (4, 'energia'), (5, 'radio'), (6, 'bitacora');

INSERT INTO cadena_cabeza (id, ultimo_orden, ultimo_hash)
VALUES (1, 0, '0000000000000000000000000000000000000000000000000000000000000000');