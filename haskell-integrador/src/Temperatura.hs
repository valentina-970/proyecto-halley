
{-# LANGUAGE OverloadedStrings #-}

module Temperatura
    ( temperatura
    , leerTemperaturaCSV
    ) where

import Dominio
import Normalizar

import Data.Aeson (object, (.=))
import Data.Text (Text)
import qualified Data.Text as T
import qualified Data.Text.IO as TIO
import Text.Read (readMaybe)

temperatura :: Crudo -> [Text] -> Either Problema Evento
temperatura c [epoch, sensor, modulo, celsius] =
    case epochUTC (T.unpack (T.strip epoch)) of

        Nothing ->
            Left (mala c "Epoch inválido")

        Just instante ->
            let sensorLimpio = T.strip sensor
                moduloLimpio = moduloNormalizado modulo
                temperaturaTexto = T.strip celsius

            in
                if T.null sensorLimpio then
                    Left (mala c "Sensor vacío")
                else if T.null moduloLimpio then
                    Left (mala c "Módulo vacío")
                else
                    case (readMaybe (T.unpack temperaturaTexto) :: Maybe Double) of

                        Nothing ->
                            Left (mala c "Temperatura inválida")

                        Just valor ->
                            if isNaN valor || isInfinite valor then
                                Left (mala c "Temperatura inválida")
                            else
                                Right (
                                    Evento
                                        ("ev-" <> rawId c)
                                        (rawId c)
                                        (Exacto instante)
                                        "temperatura"
                                        "temperatura"
                                        Desconocida
                                        (object
                                            [ "sensor" .= sensorLimpio
                                            , "modulo" .= moduloLimpio
                                            , "celsius" .= valor
                                            ]
                                        )
                                )

temperatura c _ =
    Left (mala c "Se esperaban cuatro campos")

mala :: Crudo -> Text -> Problema
mala c motivo =
    Problema
        ("pb-" <> rawId c)
        (rawId c)
        "corrupto"
        motivo
        False

leerTemperaturaCSV :: FilePath -> IO (Either Text ([Crudo], [Evento], [Problema]))
leerTemperaturaCSV ruta = do
    contenido <- TIO.readFile ruta

    let lineas = T.lines contenido
        encabezadoEsperado = ["epoch", "sensor", "modulo", "celsius"]

    case lineas of

        [] ->
            return (Left "El archivo está vacío")

        encabezado:filas ->
            let columnas = map T.strip (T.splitOn ";" encabezado)
            in
                if columnas /= encabezadoEsperado then
                    return (Left "El encabezado del CSV no es válido")
                else
                    return (Right (procesarTemperaturas (zip [1..] filas)))

procesarTemperaturas :: [(Int, Text)] -> ([Crudo], [Evento], [Problema])
procesarTemperaturas filas =
    recorrerTemperaturas filas [] [] [] []

recorrerTemperaturas :: [(Int, Text)] -> [Crudo] -> [Evento] -> [Problema] -> [Text] -> ([Crudo], [Evento], [Problema])
recorrerTemperaturas [] crudos eventos problemas _ =
    (crudos, eventos, problemas)

recorrerTemperaturas ((numero, textoFila):resto) crudos eventos problemas vistos
    | T.null (T.strip textoFila) =
        recorrerTemperaturas resto crudos eventos problemas vistos

    | otherwise =
        let numeroTexto = show numero

            identificador =
                "raw-temperatura-" <>
                T.pack (replicate (4 - length numeroTexto) '0' ++ numeroTexto)

            registro =
                Crudo
                    identificador
                    "temperatura"
                    numero
                    textoFila

            resultado =
                temperatura registro (T.splitOn ";" textoFila)

            eventosNuevos =
                case resultado of
                    Right evento -> eventos ++ [evento]
                    Left _ -> eventos

            problemasLectura =
                case resultado of
                    Left problema -> [problema]
                    Right _ -> []

            esDuplicado = textoFila `elem` vistos

            problemasDuplicado =
                if esDuplicado then
                    [Problema
                        ("pb-duplicado-" <> identificador)
                        identificador
                        "duplicado"
                        "Registro duplicado"
                        False]
                else
                    []

            crudosNuevos = crudos ++ [registro]

            problemasNuevos =
                problemas ++ problemasLectura ++ problemasDuplicado

            vistosNuevos = vistos ++ [textoFila]

        in
            recorrerTemperaturas resto crudosNuevos eventosNuevos problemasNuevos vistosNuevos
