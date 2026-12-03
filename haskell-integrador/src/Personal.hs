{-# LANGUAGE OverloadedStrings #-}

module Personal
    ( Persona(..)
    , leerPersonalCSV
    , buscarPersonal
    ) where

import Data.Text (Text)
import qualified Data.Text as T
import qualified Data.Text.IO as TIO

data Persona = Persona
    { tarjeta :: Text
    , nombre :: Text
    , cargo :: Text
    } deriving (Show, Eq)

leerPersonalCSV :: FilePath -> IO (Either Text [Persona])
leerPersonalCSV ruta = do
    contenido <- TIO.readFile ruta
    let lineas = T.lines contenido

    case lineas of
        [] ->
            return (Left "El archivo de personal está vacío")

        encabezado:filas ->
            if map T.strip (T.splitOn ";" encabezado) /= ["tarjeta", "nombre", "cargo"] then
                return (Left "El encabezado de personal no es válido")
            else
                return (Right (procesarPersonal filas))

procesarPersonal :: [Text] -> [Persona]
procesarPersonal [] = []

procesarPersonal (linea:resto) =
    case map T.strip (T.splitOn ";" linea) of
        [codigo, nombrePersona, cargoPersona]
            | not (T.null codigo) &&
              not (T.null nombrePersona) &&
              not (T.null cargoPersona) ->
                Persona codigo nombrePersona cargoPersona : procesarPersonal resto
        _ ->
            procesarPersonal resto

buscarPersonal :: [Persona] -> Text -> Maybe Persona
buscarPersonal personas codigo =
    case filter (\persona -> tarjeta persona == codigo) personas of
        [] -> Nothing
        persona:_ -> Just persona
