package com.halley7.dominio;

import com.fasterxml.jackson.databind.JsonNode;

public record LecturaEntrada(
        String clave,
        String fuente,
        String linea,
        String evidenciaId,
        JsonNode evento,
        JsonNode problema
) {
}
