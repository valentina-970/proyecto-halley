
{-# LANGUAGE OverloadedStrings #-}

module Presencia
    ( presencia
    , leerPersonas
    , leerPresenciaCSV
    ) where

import Dominio
import Normalizar

import Data.Aeson (Value(Null), object, (.=), toJSON)
import Data.Char (isDigit)
import Data.Text (Text)
import qualified Data.Text as T
import qualified Data.Text.IO as TIO
import Data.Time (Day, defaultTimeLocale, parseTimeM)
import Text.Read (readMaybe)

presencia :: Crudo -> [Text] -> Either Problema Evento
presencia c [fecha, hora, modulo, personas, estado] =
    case parseTimeM True defaultTimeLocale "%d/%m/%Y"
        (T.unpack (T.strip fecha)) :: Maybe Day of

        Nothing ->
            Left (mala c "Fecha inválida")

        Just dia ->
            case horaMinuto dia (T.strip hora) of

                Nothing ->
                    Left (mala c "Hora inválida")

                Just instante ->
                    let moduloLimpio = T.strip modulo
                        moduloFinal =
                            if moduloLimpio == "*"
                            then "*"
                            else moduloNormalizado moduloLimpio
                        estadoLimpio = T.strip estado
                    in
                        if T.null moduloLimpio then
                            Left (mala c "Módulo vacío")
                        else if estadoLimpio /= "OK" &&
                                estadoLimpio /= "SIN_ENERGIA" then
                            Left (mala c "Estado inválido")
                        else
                            case leerPersonas personas of

                                Nothing ->
                                    Left (mala c "Cantidad de personas inválida")

                                Just cantidad ->
                                    Right (
                                        Evento
                                            ("ev-" <> rawId c)
                                            (rawId c)
                                            (PorMinuto instante)
                                            "presencia"
                                            "presencia"
                                            Desconocida
                                            (object
                                                [ "modulo" .= moduloFinal
                                                , "personas" .= maybe Null toJSON cantidad
                                                , "estado" .= estadoLimpio
                                                ]
                                            )
                                    )

presencia c _ =
    Left (mala c "Se esperaban cinco campos")

leerPersonas :: Text -> Maybe (Maybe Int)
leerPersonas texto
    | T.null (T.strip texto) = Just Nothing
    | otherwise =
        case readMaybe (T.unpack (T.strip texto)) of
            Just numero
                | numero >= 0 -> Just (Just numero)
            _ -> Nothing

mala :: Crudo -> Text -> Problema
mala c motivo =
    Problema ("pb-" <> rawId c) (rawId c) "corrupto" motivo False

leerPresenciaCSV :: FilePath -> IO (Either Text ([Crudo], [Evento], [Problema]))
leerPresenciaCSV ruta = do
    contenido <- TIO.readFile ruta

    let lineas = T.lines contenido
        encabezadoEsperado =
            ["fecha", "hora", "modulo", "personas", "estado"]

    case lineas of

        [] ->
            return (Left "El archivo está vacío")

        encabezado:filas ->
            let columnas = map T.strip (T.splitOn ";" encabezado)
            in
                if columnas /= encabezadoEsperado then
                    return (Left "El encabezado del CSV no es válido")
                else
                    return (Right (procesarFilas (zip [1..] filas)))

procesarFilas :: [(Int, Text)] -> ([Crudo], [Evento], [Problema])
procesarFilas filas =
    recorrer filas [] [] [] []

recorrer :: [(Int, Text)] -> [Crudo] -> [Evento] -> [Problema] -> [Text] -> ([Crudo], [Evento], [Problema])
recorrer [] crudos eventos problemas _ =
    (crudos, eventos, problemas)


recorrer ((numero, textoFila):resto) crudos eventos problemas vistos
    | T.null (T.strip textoFila) =
        recorrer resto crudos eventos problemas vistos

    | otherwise =
        let numeroTexto = show numero
            identificador =
                "raw-presencia-" <>
                T.pack (replicate (4 - length numeroTexto) '0' ++ numeroTexto)

            registro =
                Crudo
                    identificador
                    "presencia"
                    numero
                    textoFila

            segmentos = separarFilas textoFila
            varios = length segmentos > 1

            resultados =
                zipWith
                    (procesarSegmento registro varios)
                    [1..]
                    segmentos

            eventosNuevos =
                eventos ++ [evento | Right evento <- resultados]

            problemasLectura =
                [problema | Left problema <- resultados]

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

            problemaReparacion =
                if varios then
                    [Problema
                        ("pb-reparacion-" <> identificador)
                        identificador
                        "reparacion"
                        "Se separaron dos registros pegados en una misma línea"
                        True]
                else
                    []

            crudosNuevos = crudos ++ [registro]

            problemasNuevos =
                problemas ++ problemasLectura ++ problemasDuplicado ++ problemaReparacion

            vistosNuevos = vistos ++ [textoFila]

        in
            recorrer resto crudosNuevos eventosNuevos problemasNuevos vistosNuevos


procesarSegmento :: Crudo -> Bool -> Int -> Text -> Either Problema Evento
procesarSegmento registro varios numero segmento =
    let resultado = presencia registro (T.splitOn ";" (T.strip segmento))
        sufijo = "-" <> T.pack (show numero)
    in
        case resultado of
            Right evento ->
                if varios then
                    Right (cambiarIdEvento (("ev-" <> rawId registro) <> sufijo) evento)
                else
                    Right evento

            Left problema ->
                if varios then
                    Left (cambiarIdProblema (("pb-" <> rawId registro) <> sufijo) problema)
                else
                    Left problema

cambiarIdEvento :: Text -> Evento -> Evento
cambiarIdEvento nuevoId (Evento _ idCrudo instante origen tipo identidad datos) =
    Evento nuevoId idCrudo instante origen tipo identidad datos

cambiarIdProblema :: Text -> Problema -> Problema
cambiarIdProblema nuevoId (Problema _ idCrudo tipo motivo corregido) =
    Problema nuevoId idCrudo tipo motivo corregido

separarFilas :: Text -> [Text]
separarFilas texto =
    map T.pack (recolectar (T.unpack texto) [] [])

recolectar :: String -> String -> [String] -> [String]
recolectar [] actual salida =
    reverse (if null actual then salida else reverse actual : salida)

recolectar caracteres@(caracter:resto) actual salida
    | not (null actual) && esFechaInicio caracteres =
        recolectar caracteres [] (reverse actual : salida)

    | otherwise =
        recolectar resto (caracter:actual) salida

esFechaInicio :: String -> Bool
esFechaInicio (a:b:'/':c:d:'/':e:f:g:h:_) =
    all isDigit [a,b,c,d,e,f,g,h]

esFechaInicio _ =
    False

