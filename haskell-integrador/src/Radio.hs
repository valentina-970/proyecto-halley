
{-# LANGUAGE OverloadedStrings #-}

module Radio
    ( radio
    , leerRadioCSV
    ) where

import Dominio
import Normalizar

import Data.Aeson (object, (.=))
import Data.Text (Text)
import qualified Data.Text as T
import qualified Data.Text.IO as TIO
import Data.Time (Day, defaultTimeLocale, parseTimeM)

radio :: (Text -> [Text]) -> Crudo -> [Text] -> Either Problema Evento

radio alias c [fecha, mensaje] =
    case parseTimeM True defaultTimeLocale "%d/%m/%Y" (T.unpack (T.strip fecha)) :: Maybe Day of

        Nothing ->
            Left (mala c "Fecha inválida")

        Just dia ->
            case T.stripPrefix "[" (T.strip mensaje) of

                Nothing ->
                    Left (mala c "No se encontró la hora entre corchetes")

                Just resto ->
                    let (horaTexto, restoMensaje) = T.breakOn "]" resto

                    in
                        if T.null restoMensaje then
                            Left (mala c "Formato de hora inválido")
                        else
                            case horaMinuto dia horaTexto of

                                Nothing ->
                                    Left (mala c "Hora inválida")

                                Just instante ->
                                    let textoPersona = T.strip (T.drop 1 restoMensaje)
                                        (persona, separadorContenido) = T.breakOn ":" textoPersona
                                        contenido = T.strip (T.drop 1 separadorContenido)
                                        personaLimpia = T.strip persona

                                    in
                                        if T.null personaLimpia then
                                            Left (mala c "Persona vacía")
                                        else if T.null separadorContenido then
                                            Left (mala c "No se encontró el contenido del mensaje")
                                        else if T.null contenido then
                                            Left (mala c "Mensaje vacío")
                                        else
                                            Right (
                                                Evento
                                                    ("ev-" <> rawId c)
                                                    (rawId c)
                                                    (PorMinuto instante)
                                                    "radio"
                                                    "mensaje_radio"
                                                    (resolver (alias personaLimpia))
                                                    (object
                                                        [ "persona" .= personaLimpia
                                                        , "mensaje" .= contenido
                                                        ]
                                                    )
                                            )

radio _ c _ =
    Left (mala c "Se esperaban dos campos")

mala :: Crudo -> Text -> Problema
mala c motivo =
    Problema
        ("pb-" <> rawId c)
        (rawId c)
        "corrupto"
        motivo
        False

leerRadioCSV :: (Text -> [Text]) -> FilePath -> IO (Either Text ([Crudo], [Evento], [Problema]))
leerRadioCSV alias ruta = do
    contenido <- TIO.readFile ruta

    let lineas = T.lines contenido
        encabezadoEsperado = ["fecha", "mensaje"]

    case lineas of

        [] ->
            return (Left "El archivo está vacío")

        encabezado:filas ->
            let columnas = map T.strip (T.splitOn ";" encabezado)

            in
                if columnas /= encabezadoEsperado then
                    return (Left "El encabezado del CSV no es válido")
                else
                    return (Right (procesarRadio alias (zip [1..] filas)))

procesarRadio :: (Text -> [Text]) -> [(Int, Text)] -> ([Crudo], [Evento], [Problema])
procesarRadio alias filas =
    recorrerRadio alias filas [] [] [] []

recorrerRadio :: (Text -> [Text]) -> [(Int, Text)] -> [Crudo] -> [Evento] -> [Problema] -> [Text] -> ([Crudo], [Evento], [Problema])
recorrerRadio _ [] crudos eventos problemas _ =
    (crudos, eventos, problemas)

recorrerRadio alias ((numero, textoFila):resto) crudos eventos problemas vistos
    | T.null (T.strip textoFila) =
        recorrerRadio alias resto crudos eventos problemas vistos

    | otherwise =
        let numeroTexto = show numero

            identificador =
                "raw-radio-" <>
                T.pack (replicate (4 - length numeroTexto) '0' ++ numeroTexto)

            registro =
                Crudo
                    identificador
                    "radio"
                    numero
                    textoFila

            resultado =
                radio alias registro (T.splitOn ";" textoFila)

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
            recorrerRadio alias resto crudosNuevos eventosNuevos problemasNuevos vistosNuevos
