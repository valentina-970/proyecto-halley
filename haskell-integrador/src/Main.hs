
{-# LANGUAGE OverloadedStrings #-}
{-# LANGUAGE InstanceSigs #-}
{-# LANGUAGE CPP #-}

module Main (main) where

import Web.Scotty (scotty, get, post, json, jsonData)
import Data.Aeson (Value, object, (.=))
import Control.Monad.IO.Class (liftIO)
import System.FilePath ((</>))
import System.Directory (doesDirectoryExist)
import Data.Aeson (Value(..), object, (.=))
import Data.Aeson.Types (Parser)
import Data.Aeson (FromJSON(..), withObject, (.:))
import qualified Data.Aeson.KeyMap
import qualified Data.Text as T
import Web.Scotty (ActionM, scotty, get, post, json, jsonData)
import Data.Time (addUTCTime, defaultTimeLocale, formatTime, parseTimeM)
import qualified Data.Aeson.Key as Key
import qualified Data.Vector as V
import System.Directory (doesDirectoryExist, createDirectoryIfMissing)
#ifdef mingw32_HOST_OS
import System.Win32.Process (getCurrentProcessId)
#else
import System.Posix.Process (getProcessID)
#endif

import Dominio
import Tarjetas
import Presencia
import Temperatura
import Radio
import Energia
import Bitacora
import Alias
import Serializar
import Personal

data SolicitudLectura = SolicitudLectura
    { fuenteSolicitud :: T.Text
    , lineaSolicitud :: T.Text
    , evidenciaSolicitud :: T.Text
    }

instance FromJSON SolicitudLectura where
    parseJSON :: Value -> Parser SolicitudLectura
    parseJSON = withObject "SolicitudLectura" $ \datos -> do
        fuente <- datos .: "fuente"
        linea <- datos .: "linea"
        evidencia <- datos .: "evidencia_id"

        return (SolicitudLectura fuente linea evidencia)

main :: IO ()
main = do
    createDirectoryIfMissing True (".." </> "trabajo" </> "pids")
#ifdef mingw32_HOST_OS
    proceso <- getCurrentProcessId
#else
    proceso <- getProcessID
#endif
    writeFile (".." </> "trabajo" </> "pids" </> "integrador.pid") (show proceso)

    scotty 8081 $ do

        get "/salud" $ do
            json (object
                [ "servicio" .= ("integrador" :: String)
                , "estado" .= ("ok" :: String)
                ])

        post "/integrar" $ do
            solicitud <- jsonData :: ActionM Value

            let directorioSolicitado =
                    case solicitud of
                        Object datos ->
                            case Data.Aeson.KeyMap.lookup "directorio" datos of
                                Just (String ruta) -> T.unpack ruta
                                _ -> "datos"
                        _ -> "datos"

            existe <- liftIO (doesDirectoryExist directorioSolicitado)

            let rutaDatos =
                    if existe then
                        directorioSolicitado
                    else
                        ".." </> directorioSolicitado

            mapaAlias <- liftIO (
                leerAliasCSV (rutaDatos </> "alias_persona.csv")
                )

            resultadoPersonal <- liftIO (
                leerPersonalCSV (rutaDatos </> "personal.csv")
                )

            resultadoTarjetas <- case resultadoPersonal of
                Left errorPersonal ->
                    return (Left errorPersonal)

                Right personas ->
                    liftIO (
                        leerTarjetasCSV (buscarAlias mapaAlias) (buscarNombre personas) (rutaDatos </> "tarjetas.csv")
                        )

            resultadoPresencia <- liftIO (
                leerPresenciaCSV (rutaDatos </> "presencia.csv")
                )

            resultadoTemperatura <- liftIO (
                leerTemperaturaCSV (rutaDatos </> "temperatura.csv")
                )

            resultadoRadio <- liftIO (
                leerRadioCSV (buscarAlias mapaAlias) (rutaDatos </> "radio.csv")
                )

            resultadoEnergia <- liftIO (
                leerEnergiaJSON (rutaDatos </> "energia.json")
                )

            resultadoBitacora <- liftIO (
                leerBitacora (buscarAlias mapaAlias) (rutaDatos </> "bitacora.txt")
                )

            let resultados =
                    [ resultadoTarjetas
                    , resultadoPresencia
                    , resultadoTemperatura
                    , resultadoRadio
                    , resultadoEnergia
                    , resultadoBitacora
                    ]

            case sequence resultados of
                Left errorLectura ->
                    json (object
                        [ "error" .= errorLectura
                        ])

                Right datos ->
                    let crudos =
                            concatMap (\(c, _, _) -> c) datos

                        eventos =
                            concatMap (\(_, e, _) -> e) datos

                        problemas =
                            concatMap (\(_, _, p) -> p) datos

                    in json (object
                        [ "crudos" .= map crudoJSON crudos
                        , "eventos" .= map eventoJSON eventos
                        , "problemas" .= map problemaJSON problemas
                        ])
        post "/aplicar-correcciones" $ do
            solicitud <- jsonData :: ActionM Value

            let (eventos, correcciones) =
                    case solicitud of
                        Object campos ->
                            let eventosRecibidos =
                                    case Data.Aeson.KeyMap.lookup (Key.fromText "eventos") campos of
                                        Just (Array lista) -> V.toList lista
                                        _ -> []

                                correccionesRecibidas =
                                    case Data.Aeson.KeyMap.lookup (Key.fromText "correcciones") campos of
                                        Just (Array lista) -> V.toList lista
                                        _ -> []

                            in (eventosRecibidos, correccionesRecibidas)

                        _ -> ([], [])

            let eventosAjustados =
                    aplicarCorrecciones eventos correcciones

            json (object
                [ "eventos" .= eventosAjustados
                ])

        post "/validar-lectura" $ do
            solicitud <- jsonData :: ActionM SolicitudLectura

            mapaAlias <- liftIO (
                leerAliasCSV "../datos/alias_persona.csv"
                )

            resultadoPersonal <- liftIO (
                leerPersonalCSV "../datos/personal.csv"
                )

            let personal =
                    case resultadoPersonal of
                        Right personas -> buscarNombre personas
                        Left _ -> \_ -> []

            let resultado =
                    validarLectura (buscarAlias mapaAlias) personal solicitud

            case resultado of
                Right evento ->
                    json (object
                        [ "evento" .= eventoJSON evento
                        , "problema" .= (Nothing :: Maybe T.Text)
                        ])

                Left problema ->
                    json (object
                        [ "evento" .= (Nothing :: Maybe T.Text)
                        , "problema" .= problemaJSON problema
                        ])

buscarNombre :: [Persona] -> T.Text -> [T.Text]
buscarNombre personas codigo =
    case buscarPersonal personas codigo of
        Just persona ->
            [nombre persona]

        Nothing ->
            []

validarLectura :: (T.Text -> [T.Text]) -> (T.Text -> [T.Text]) -> SolicitudLectura -> Either Problema Evento
validarLectura alias personal solicitud =
    let fuenteActual = fuenteSolicitud solicitud
        lineaActual = lineaSolicitud solicitud
        evidenciaActual = evidenciaSolicitud solicitud

        registro = Crudo evidenciaActual fuenteActual 1 lineaActual

        campos = map T.strip (T.splitOn "," lineaActual)

        resultadoParser =
            case fuenteActual of
                "tarjetas" ->
                    Tarjetas.tarjeta alias personal registro campos

                "presencia" ->
                    presencia registro (map T.strip (T.splitOn ";" lineaActual))

                "temperatura" ->
                    temperatura registro (map T.strip (T.splitOn ";" lineaActual))

                _ ->
                    Left (Problema
                        ("pb-" <> evidenciaActual)
                        evidenciaActual
                        "fuente_invalida"
                        "La fuente no es válida"
                        False)

    in
        case resultadoParser of
            Right (Evento _ evidencia instante fuente tipo identidad datos) ->
                Right (Evento
                    ("ev-" <> T.drop 4 evidencia)
                    evidencia
                    instante
                    fuente
                    tipo
                    identidad
                    datos
                    )

            Left problema ->
                Left problema

ajustarFecha :: T.Text -> Int -> Maybe T.Text
ajustarFecha fecha segundos =
    case parseTimeM True defaultTimeLocale "%Y-%m-%dT%H:%M:%SZ" (T.unpack fecha) of
        Nothing ->
            Nothing

        Just instante ->
            let fechaNueva = addUTCTime (fromIntegral segundos) instante
            in Just (T.pack (formatTime defaultTimeLocale "%Y-%m-%dT%H:%M:%SZ" fechaNueva))

ajustarEvento :: T.Text -> Int -> Value -> Value
ajustarEvento fuenteCorreccion segundos evento =
    case evento of
        Object campos ->
            case Data.Aeson.KeyMap.lookup (Key.fromText "fuente") campos of
                Just (String fuenteEvento) ->
                    if fuenteEvento == fuenteCorreccion then
                        case Data.Aeson.KeyMap.lookup (Key.fromText "ts") campos of
                            Just (String fecha) ->
                                case ajustarFecha fecha segundos of
                                    Just fechaNueva ->
                                        Object (Data.Aeson.KeyMap.insert
                                            (Key.fromText "ts")
                                            (String fechaNueva)
                                            campos
                                            )

                                    Nothing -> evento

                            _ -> evento
                    else
                        evento

                _ -> evento

        _ -> evento

aplicarCorrecciones :: [Value] -> [Value] -> [Value]
aplicarCorrecciones eventos correcciones =
    foldl aplicarUnaCorreccion eventos correcciones

aplicarUnaCorreccion :: [Value] -> Value -> [Value]
aplicarUnaCorreccion eventos correccion =
    case correccion of
        Object campos ->
            case ( Data.Aeson.KeyMap.lookup (Key.fromText "tipo") campos
                 , Data.Aeson.KeyMap.lookup (Key.fromText "fuente") campos
                 , Data.Aeson.KeyMap.lookup (Key.fromText "segundos") campos
                 ) of

                (Just (String "desfase_reloj"), Just (String fuenteCorreccion), Just (Number segundos)) ->
                    map (ajustarEvento fuenteCorreccion (round segundos)) eventos

                _ ->
                    eventos

        _ ->
            eventos
