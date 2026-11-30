module Dominio where

import Data.Aeson (Value)
import Data.Text (Text)
import Data.Time (UTCTime)

data Instante =
    Exacto UTCTime
    | PorMinuto UTCTime
    | Aproximado UTCTime Int
    deriving (Show)

data Identidad =
    Resuelta Text
    | Ambigua [Text]
    | Desconocida
    deriving (Show)

data Crudo = Crudo
    { rawId :: Text
    , fuente :: Text
    , ordinal :: Int
    , linea :: Text
    } deriving (Show)

data Evento = Evento Text Text Instante Text Text Identidad Value
    deriving (Show)

data Problema = Problema Text Text Text Text Bool
    deriving (Show)

data Hallazgos = Hallazgos [Evento] [Problema]
    deriving (Show)

resolver :: [Text] -> Identidad
resolver [] = Desconocida
resolver [p] = Resuelta p
resolver ps = Ambigua ps
