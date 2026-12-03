
{-# LANGUAGE OverloadedStrings #-}

module Bitacora
    ( bitacora
    , leerBitacora
    ) where

import Dominio
import Normalizar

import Data.Aeson (Value, object, (.=))
import Data.Char (isAlphaNum)
import Data.List (nub)
import Data.Text (Text)
import qualified Data.Text as T
import qualified Data.Text.IO as TIO
import Data.Time

leerFecha :: Text -> Maybe Day
leerFecha texto =
    parseTimeM True defaultTimeLocale "%d/%m/%Y"
        (T.unpack (T.strip (texto <> "/2041")))

leerHora :: Day -> Text -> Maybe UTCTime
leerHora dia texto =
    horaMinuto dia (T.strip texto)

leerInstante :: Day -> Text -> Maybe Instante
leerInstante dia texto
    | T.null horaLimpia =
        Just (Aproximado (UTCTime dia (secondsToDiffTime 43200)) 43200)

    | "aprox." `T.isInfixOf` horaLimpia =
        case leerHora dia (T.replace " aprox." "" horaLimpia) of
            Nothing -> Nothing
            Just instante -> Just (Aproximado instante 600)

    | otherwise =
        case leerHora dia horaLimpia of
            Nothing -> Nothing
            Just instante -> Just (Exacto instante)

    where
        horaLimpia = T.strip texto

bitacora :: (Text -> [Text]) -> Crudo -> [Text] -> Either Problema Evento

bitacora alias c [fecha, hora, autor, texto] =
    case leerFecha fecha of

        Nothing ->
            Left (mala c "Fecha inválida")

        Just dia ->
            case leerInstante dia hora of

                Nothing ->
                    Left (mala c "Hora inválida")

                Just instante ->
                    if T.null (T.strip autor) then
                        Left (mala c "Falta el autor de la nota")
                    else if T.null (T.strip texto) then
                        Left (mala c "La nota está vacía")
                    else
                        let menciones = detectarMenciones alias texto
                            perdida = buscarTarjetaPerdida alias texto

                        in
                            Right (
                                Evento
                                    ("ev-" <> rawId c)
                                    (rawId c)
                                    instante
                                    "bitacora"
                                    "bitacora"
                                    (Resuelta (T.strip autor))
                                    (object
                                        [ "texto" .= T.strip texto
                                        , "menciones" .= menciones
                                        , "tarjeta_perdida" .= perdida
                                        ]
                                    )
                            )

bitacora _ c _ =
    Left (mala c "Se esperaban cuatro campos")

mala :: Crudo -> Text -> Problema
mala c motivo =
    Problema
        ("pb-" <> rawId c)
        (rawId c)
        "corrupto"
        motivo
        False

detectarMenciones :: (Text -> [Text]) -> Text -> [Value]
detectarMenciones alias texto =
    map crearMencion nombresEncontrados
    where
        palabras = map limpiarPalabra (T.words texto)

        limpiarPalabra palabra =
            T.dropAround
                (\caracter -> not (isAlphaNum caracter || caracter == '-'))
                palabra

        nombresEncontrados =
            nub
                [ palabra
                | palabra <- palabras
                , not (null (alias (T.toCaseFold palabra)))
                ]

        crearMencion palabra =
            let candidatos = alias (T.toCaseFold palabra)

                estado :: Text
                estado =
                    if length candidatos == 1 then
                        "resuelta"
                    else
                        "ambigua"

            in object
                [ "texto" .= palabra
                , "estado" .= estado
                , "candidatos" .= candidatos
                ]

buscarTarjetaPerdida :: (Text -> [Text]) -> Text -> Maybe Text
buscarTarjetaPerdida alias texto =
    if hayPerdida then
        case personasEncontradas of
            persona:_ -> Just persona
            [] -> Nothing
    else
        Nothing
    where
        textoNormalizado = T.toCaseFold texto

        hayPerdida =
            "perdi" `T.isInfixOf` textoNormalizado &&
            "tarjeta" `T.isInfixOf` textoNormalizado

        palabras = T.words texto

        personasEncontradas =
            [ persona
            | palabra <- palabras
            , let nombre = T.toCaseFold (T.dropAround (\caracter -> not (isAlphaNum caracter || caracter == '-')) palabra)
            , [persona] <- [alias nombre]
            ]

leerBitacora :: (Text -> [Text]) -> FilePath -> IO (Either Text ([Crudo], [Evento], [Problema]))
leerBitacora alias ruta = do
    contenido <- TIO.readFile ruta

    let lineas = T.lines contenido

        registros =
            zip [1..] lineas

        resultado =
            recorrerBitacora alias registros [] [] []

    return (Right resultado)


recorrerBitacora :: (Text -> [Text]) -> [(Int, Text)] -> [Crudo] -> [Evento] -> [Problema] -> ([Crudo], [Evento], [Problema])
recorrerBitacora _ [] crudos eventos problemas =
    (crudos, eventos, problemas)

recorrerBitacora alias ((numero, textoFila):resto) crudos eventos problemas
    | T.null (T.strip textoFila) =
        recorrerBitacora alias resto crudos eventos problemas

    | otherwise =
        let numeroTexto = show numero

            identificador =
                "raw-bitacora-" <>
                T.pack (replicate (4 - length numeroTexto) '0' ++ numeroTexto)

            registro =
                Crudo
                    identificador
                    "bitacora"
                    numero
                    textoFila

            resultado =
                bitacora alias registro (T.splitOn ";" textoFila)

            crudosNuevos =
                crudos ++ [registro]

            eventosNuevos =
                case resultado of
                    Right evento -> eventos ++ [evento]
                    Left _ -> eventos

            problemasNuevos =
                case resultado of
                    Left problema -> problemas ++ [problema]
                    Right _ -> problemas

        in
            recorrerBitacora alias resto crudosNuevos eventosNuevos problemasNuevos
