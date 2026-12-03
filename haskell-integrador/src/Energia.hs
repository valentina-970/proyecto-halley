
{-# LANGUAGE OverloadedStrings #-}

module Energia
    ( energia
    , leerEnergiaJSON
    ) where

import Dominio
import Normalizar

import Data.Aeson
import qualified Data.Aeson as A
import qualified Data.ByteString.Lazy as BL
import Data.Aeson.Types (parseMaybe)
import qualified Data.ByteString as BS
import Control.Exception (IOException, try)
import Data.Text (Text)
import qualified Data.Text as T
import Data.Time
import qualified Data.Map.Strict as M
import qualified Data.Text.Encoding as TE

energia :: Crudo -> Value -> Either Problema Evento
energia c (Object datos) =
    case (parseMaybe (.: "fecha") datos :: Maybe Text,
          parseMaybe (.: "tipo") datos :: Maybe Text) of

        (Just fecha, Just tipo) ->
            case parseTimeM True defaultTimeLocale "%Y-%m-%dT%H:%M:%SZ" (T.unpack fecha) :: Maybe UTCTime of

                Nothing ->
                    Left (mala c "Fecha inválida")

                Just instante ->
                    crearEvento c datos tipo instante

        _ ->
            Left (mala c "Faltan los campos fecha o tipo")

energia c _ =
    Left (mala c "El registro debe ser un objeto JSON")

crearEvento :: Crudo -> Object -> Text -> UTCTime -> Either Problema Evento
crearEvento c datos tipo instante =
    case tipo of

        "corte_energia" ->
            case parseMaybe (.: "afecta") datos :: Maybe [Text] of

                Nothing ->
                    Left (mala c "Falta el campo afecta")

                Just modulos
                    | null modulos ->
                        Left (mala c "Debe indicar al menos un módulo afectado")

                    | any T.null (map moduloNormalizado modulos) ->
                        Left (mala c "Los módulos afectados no pueden estar vacíos")

                    | length modulos /= length (unique (map moduloNormalizado modulos)) ->
                        Left (mala c "No se permiten módulos afectados repetidos")

                    | otherwise ->
                        Right (
                            Evento
                                ("ev-" <> rawId c)
                                (rawId c)
                                (Exacto instante)
                                "energia"
                                tipo
                                Desconocida
                                (object
                                    [ "afecta" .= map moduloNormalizado modulos
                                    , "nota" .= (parseMaybe (.: "nota") datos :: Maybe Text)
                                    , "observacion_baterias" .= (parseMaybe (.: "observacion_baterias") datos :: Maybe Text)
                                    ]
                                )
                        )
        "energia_restablecida" ->
            Right (
                Evento
                    ("ev-" <> rawId c)
                    (rawId c)
                    (Exacto instante)
                    "energia"
                    tipo
                    Desconocida
                    (object
                        [ "nota" .= (parseMaybe (.: "nota") datos :: Maybe Text)
                        , "observacion_baterias" .= (parseMaybe (.: "observacion_baterias") datos :: Maybe Text)
                        ]
                    )
            )

        "lectura_energia" ->
            case parseMaybe (.: "consumo_kw") datos :: Maybe (M.Map Text Double) of

                Nothing ->
                    Left (mala c "El campo consumo_kw debe contener valores numéricos")

                Just consumos
                    | M.null consumos ->
                        Left (mala c "El consumo eléctrico no puede estar vacío")

                    | any T.null (map moduloNormalizado (M.keys consumos)) ->
                        Left (mala c "Los módulos de consumo no pueden estar vacíos")

                    | length (M.keys consumos) /= length (unique (map moduloNormalizado (M.keys consumos))) ->
                        Left (mala c "No se permiten módulos de consumo repetidos")

                    | any (< 0) (M.elems consumos) ->
                        Left (mala c "El consumo eléctrico no puede ser negativo")
                    | otherwise ->
                        Right (
                            Evento
                                ("ev-" <> rawId c)
                                (rawId c)
                                (Exacto instante)
                                "energia"
                                tipo
                                Desconocida
                                (object
                                    [ "consumo_kw" .= M.mapKeys moduloNormalizado consumos
                                    , "observacion_baterias" .= (parseMaybe (.: "observacion_baterias") datos :: Maybe Text)
                                    ]
                                )
                        )

        _ ->
            Left (mala c "Tipo de evento de energía desconocido")


unique :: Eq a => [a] -> [a]
unique [] = []
unique (x:xs)
    | x `elem` xs = unique xs
    | otherwise = x : unique xs

mala :: Crudo -> Text -> Problema
mala c motivo =
    Problema
        ("pb-" <> rawId c)
        (rawId c)
        "corrupto"
        motivo
        False

leerEnergiaJSON :: FilePath -> IO (Either Text ([Crudo], [Evento], [Problema]))
leerEnergiaJSON ruta = do
    resultado <- try (BS.readFile ruta) :: IO (Either IOException BS.ByteString)

    case resultado of

        Left errorLectura ->
            return (Left ("No se pudo leer el archivo " <> T.pack ruta <> ": " <> T.pack (show errorLectura)))

        Right contenido
            | BS.null contenido ->
                return (Left ("El archivo " <> T.pack ruta <> " está vacío"))

            | otherwise ->
                case eitherDecodeStrict' contenido :: Either String [Value] of

                    Left errorJSON ->
                        return (Left (T.pack errorJSON))

                    Right registros
                        | null registros ->
                            return (Left ("El archivo " <> T.pack ruta <> " no contiene registros"))

                        | otherwise ->
                            return (Right (procesarEnergia registros))

procesarEnergia :: [Value] -> ([Crudo], [Evento], [Problema])
procesarEnergia registros =
    recorrer registros 1 [] [] []

recorrer :: [Value] -> Int -> [Crudo] -> [Evento] -> [Problema] -> ([Crudo], [Evento], [Problema])
recorrer [] _ crudos eventos problemas =
    (crudos, eventos, problemas)

recorrer (registro:resto) numero crudos eventos problemas =
    let numeroTexto = show numero

        identificador =
            "raw-energia-" <>
            T.pack (replicate (4 - length numeroTexto) '0' ++ numeroTexto)

        crudo =
            Crudo identificador "energia" numero
                (TE.decodeUtf8 (BL.toStrict (A.encode registro)))

        resultado = energia crudo registro

        crudosNuevos = crudos ++ [crudo]

    in
        case resultado of

            Right evento ->
                recorrer resto (numero + 1) crudosNuevos (eventos ++ [evento]) problemas

            Left problema ->
                recorrer resto (numero + 1) crudosNuevos eventos (problemas ++ [problema])
