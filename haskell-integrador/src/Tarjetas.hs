{-# LANGUAGE OverloadedStrings #-}

module Tarjetas
    ( tarjeta
    , leerTarjetasCSV
    ) where

import Dominio
import Data.Aeson (object, (.=))
import Data.Text (Text)
import qualified Data.Text as T
import qualified Data.Text.IO as TIO
import Data.Time (defaultTimeLocale, parseTimeM)


tarjeta :: (Text -> [Text]) -> (Text -> [Text]) -> Crudo -> [Text] -> Either Problema Evento

tarjeta alias personal c [hora,credencial,puerta,desde,hacia,resultado] =
    case parseTimeM True defaultTimeLocale "%Y-%m-%dT%H:%M:%S" (T.unpack hora) of

        Just t
            | T.null (T.strip credencial) ->
                Left (mala c "Credencial vacía")

            | T.null (T.strip puerta) ->
                Left (mala c "Puerta vacía")

            | T.null (T.strip desde) ->
                Left (mala c "Origen vacío")

            | T.null (T.strip hacia) ->
                Left (mala c "Destino vacío")

            | resultado `elem` ["OK","DENEGADO"] ->
                Right (Evento ("ev-" <> rawId c) (rawId c) (Exacto t) "tarjetas"
                "paso_puerta" (resolver (personal credencial))
                (object ["tarjeta" .= credencial, "puerta" .= puerta, "desde" .= desde,
                "hacia" .= hacia, "resultado" .= resultado]))

            | otherwise ->
                Left (mala c "Resultado inválido")

        Nothing ->
            Left (mala c "Fecha inválida")

tarjeta _ _ c _ = Left (mala c "Se esperaban seis campos")

mala :: Crudo -> Text -> Problema
mala c motivo = Problema ("pb-" <> rawId c) (rawId c) "corrupto" motivo False

leerTarjetasCSV :: (Text -> [Text]) -> (Text -> [Text]) -> FilePath -> IO (Either Text ([Crudo], [Evento], [Problema]))
leerTarjetasCSV alias personal ruta = do
    contenido <- TIO.readFile ruta

    let lineas = T.lines contenido
        encabezadoEsperado =
            ["hora", "credencial", "puerta", "desde", "hacia", "resultado"]

    case lineas of

        [] ->
            return (Left "El archivo está vacío")

        encabezado:filas ->
            let columnas = map T.strip (T.splitOn ";" encabezado)

            in
                if columnas /= encabezadoEsperado then
                    return (Left "El encabezado del CSV no es válido")
                else
                    return (Right (procesarTarjetas alias personal (zip [1..] filas)))

procesarTarjetas :: (Text -> [Text]) -> (Text -> [Text]) -> [(Int, Text)] -> ([Crudo], [Evento], [Problema])
procesarTarjetas alias personal filas =
    recorrerTarjetas alias personal filas [] [] [] []

recorrerTarjetas :: (Text -> [Text]) -> (Text -> [Text]) -> [(Int, Text)] -> [Crudo] -> [Evento] -> [Problema] -> [Text] -> ([Crudo], [Evento], [Problema])
recorrerTarjetas _ _ [] crudos eventos problemas _ =
    (crudos, eventos, problemas)

recorrerTarjetas alias personal ((numero, textoFila):resto) crudos eventos problemas vistos
    | T.null (T.strip textoFila) =
        recorrerTarjetas alias personal resto crudos eventos problemas vistos

    | otherwise =
        let numeroTexto = show numero

            identificador =
                "raw-tarjetas-" <>
                T.pack (replicate (4 - length numeroTexto) '0' ++ numeroTexto)

            registro =
                Crudo identificador "tarjetas" numero textoFila

            resultado =
                tarjeta alias personal registro (map T.strip (T.splitOn ";" textoFila))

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

        in
            recorrerTarjetas
                alias
                personal
                resto
                crudosNuevos
                eventosNuevos
                problemasNuevos
                (vistos ++ [textoFila])
