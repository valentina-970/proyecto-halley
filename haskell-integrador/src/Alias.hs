{-# LANGUAGE OverloadedStrings #-}

module Alias where

import qualified Data.Text as T
import Data.Text (Text)
import qualified Data.Text.IO as TIO
import qualified Data.Map.Strict as M

leerAliasCSV :: FilePath -> IO (M.Map Text [Text])
leerAliasCSV ruta = do
    contenido <- TIO.readFile ruta
    let lineas = T.lines contenido
    let registros = drop 1 lineas
    let mapa = foldl agregar M.empty registros
    return mapa

agregar :: M.Map Text [Text] -> Text -> M.Map Text [Text]
agregar mapa linea =
    case T.splitOn ";" linea of
        [alias, tarjeta] ->
            let nombre = T.toCaseFold (T.strip alias)
                codigo = T.strip tarjeta
            in M.insertWith (++) nombre [codigo] mapa

        _ -> mapa

buscarAlias :: M.Map Text [Text] -> Text -> [Text]
buscarAlias mapa nombre =
    case M.lookup (T.toCaseFold (T.strip nombre)) mapa of
        Just tarjetas -> tarjetas
        Nothing -> []
