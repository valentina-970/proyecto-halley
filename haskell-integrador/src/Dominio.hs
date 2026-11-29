module Dominio where

import Data.Aeson (Value)
import Data.Text (Text)
import Data.Time (UTCTime)

data Instante =
    Exacto UTCTime
    | PorMinuto UTCTime
    | Aproximado UTCTime Int

data Identidad =
    Resuelta Text
    | Ambigua [Text]
    | Desconocida

data Crudo = Crudo
    { rawId :: Text
    , fuente :: Text
    , ordinal :: Int
    , linea :: Text
    }

data Evento = Evento Text Text Instante Text Text Identidad Value

data Problema = Problema Text Text Text Text Bool

data Hallazgos = Hallazgos [Evento] [Problema]

resolver :: [Text] -> Identidad
resolver [] = Desconocida
resolver [p] = Resuelta p
resolver ps = Ambigua ps
