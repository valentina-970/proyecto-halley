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
}
