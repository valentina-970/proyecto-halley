{-# LANGUAGE OverloadedStrings #-}

module Serializar
    ( crudoJSON
    , eventoJSON
    , problemaJSON
    ) where

import Dominio
import Data.Aeson (Value, object, (.=))
import qualified Data.Text as T
import Data.Time (defaultTimeLocale, formatTime)

crudoJSON :: Crudo -> Value
crudoJSON crudo = object
    [ "id" .= rawId crudo
    , "fuente" .= fuente crudo
    , "ordinal" .= ordinal crudo
    , "linea" .= linea crudo
    ]

eventoJSON :: Evento -> Value
eventoJSON (Evento identificador evidencia instante origen tipo identidad datos) =
    object
        [ "id" .= identificador
        , "evidencia_id" .= evidencia
        , "ts" .= fechaJSON instante
        , "precision" .= precisionJSON instante
        , "margen_s" .= margenJSON instante
        , "fuente" .= origen
        , "tipo" .= tipo
        , "persona" .= identidadJSON identidad
        , "datos" .= datos
        ]

problemaJSON :: Problema -> Value
problemaJSON (Problema identificador evidencia tipo motivo usado) =
    object
        [ "id" .= identificador
        , "evidencia_id" .= evidencia
        , "tipo" .= tipo
        , "motivo" .= motivo
        , "usado" .= usado
        ]

fechaJSON :: Instante -> T.Text
fechaJSON instante =
    let fecha = case instante of
            Exacto tiempo -> tiempo
            PorMinuto tiempo -> tiempo
            Aproximado tiempo _ -> tiempo
    in T.pack (formatTime defaultTimeLocale "%Y-%m-%dT%H:%M:%SZ" fecha)

precisionJSON :: Instante -> T.Text
precisionJSON instante =
    case instante of
        Exacto _ -> "exacta"
        PorMinuto _ -> "minuto"
        Aproximado _ _ -> "aproximada"

margenJSON :: Instante -> Int
margenJSON instante =
    case instante of
        Exacto _ -> 0
        PorMinuto _ -> 60
        Aproximado _ margen -> margen

identidadJSON :: Identidad -> Value
identidadJSON identidad =
    case identidad of
        Resuelta persona ->
            object
                [ "estado" .= ("resuelta" :: T.Text)
                , "candidatos" .= [persona]
                ]
        Ambigua personas ->
            object
                [ "estado" .= ("ambigua" :: T.Text)
                , "candidatos" .= personas
                ]
        Desconocida ->
            object
                [ "estado" .= ("desconocida" :: T.Text)
                , "candidatos" .= ([] :: [T.Text])
                ]
