{-# LANGUAGE OverloadedStrings #-}

module Tarjetas where

import Dominio
import Data.Aeson (object, (.=))
import Data.Text (Text)
import qualified Data.Text as T
import Data.Time (defaultTimeLocale, parseTimeM)


tarjeta :: (Text -> [Text]) -> Crudo -> [Text] -> Either Problema Evento

tarjeta alias c [hora,credencial,puerta,desde,hacia,resultado] =
    case parseTimeM True defaultTimeLocale "%Y-%m-%dT%H:%M:%S" (T.unpack hora) of

        Just t
            | T.null (T.strip credencial) ->
                Left (mala c "Credencial vacía")

            | T.null (T.strip puerta) ->
                Left (mala c "Puerta vacía")

            | T.null (T.strip desde) ->
                Left (mala c "Origen vacío")

            | T.null (T.strip hacia) ->
                Left (mala c "Destino vacío")

            | resultado `elem` ["OK","DENEGADO"] ->
                Right (Evento ("ev-" <> rawId c) (rawId c) (Exacto t) "tarjetas"
                "paso_puerta" (resolver (alias credencial))
                (object ["tarjeta" .= credencial, "puerta" .= puerta, "desde" .= desde,
                "hacia" .= hacia, "resultado" .= resultado]))

            | otherwise ->
                Left (mala c "Resultado inválido")

        Nothing ->
            Left (mala c "Fecha inválida")

tarjeta _ c _ = Left (mala c "Se esperaban seis campos")

mala :: Crudo -> Text -> Problema
mala c motivo = Problema ("pb-" <> rawId c) (rawId c) "corrupto" motivo False
