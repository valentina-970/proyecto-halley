package com.halley7.custodia;

import com.fasterxml.jackson.databind.JsonNode;
import com.halley7.dominio.LecturaEntrada;

public interface RepositorioEvidencia {

    JsonNode agregar(LecturaEntrada lectura) throws Exception;

    JsonNode agregarLote(JsonNode lote) throws Exception;

    JsonNode verificarCadena() throws Exception;

    JsonNode agregarCorreccion(JsonNode correccion) throws Exception;

    JsonNode obtenerSnapshot(long version, String modo) throws Exception;

    JsonNode estado() throws Exception;

    JsonNode guardarConsulta(JsonNode entrada) throws Exception;

    JsonNode obtenerConsulta(String id) throws Exception;

    JsonNode reconstruirConsulta(String id) throws Exception;
}
