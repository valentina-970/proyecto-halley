{-# LANGUAGE OverloadedStrings #-}

module Main (main) where

import Alias
import Bitacora
import Dominio
import Energia
import Presencia
import Radio
import Temperatura
import Tarjetas
import Personal

import qualified Data.Text as T
import qualified Data.Text.IO as TIO
import qualified Data.Map.Strict as M

procesarLinea :: M.Map T.Text [T.Text] -> Int -> T.Text -> Either Problema Evento

main :: IO ()

main = do
    mapa <- leerAliasCSV "..\\datos\\alias_persona.csv"

    contenido <- TIO.readFile "..\\datos\\bitacora.txt"

    let lineas = T.lines contenido

    let resultados = zipWith (procesarLinea mapa) [1..] lineas

    putStrLn "Resultados de la bitacora:"

    mapM_ print resultados

    putStrLn "\nResultados de presencia:"

    resultadoPresencia <- leerPresenciaCSV "..\\datos\\presencia.csv"

    case resultadoPresencia of
        Left mensaje ->
            print mensaje

        Right (eventos, problemas) -> do
            putStrLn "Eventos de presencia:"
            mapM_ print eventos

            putStrLn "Problemas de presencia:"
            mapM_ print problemas

    putStrLn "\nResultados de temperatura:"

    resultadoTemperatura <- leerTemperaturaCSV "..\\datos\\temperatura.csv"

    case resultadoTemperatura of
        Left mensaje ->
            print mensaje

        Right (eventos, problemas) -> do
            putStrLn "Eventos de temperatura:"
            mapM_ print eventos

            putStrLn "Problemas de temperatura:"
            mapM_ print problemas

    putStrLn "\nResultados de radio:"

    resultadoRadio <- leerRadioCSV (buscarAlias mapa) "..\\datos\\radio.csv"

    case resultadoRadio of
        Left mensaje ->
            print mensaje

        Right (eventos, problemas) -> do
            putStrLn "Eventos de radio:"
            mapM_ print eventos

            putStrLn "Problemas de radio:"
            mapM_ print problemas

    putStrLn "\nResultados de energía:"

    resultadoEnergia <- leerEnergiaJSON "..\\datos\\energia.json"

    case resultadoEnergia of
        Left mensaje ->
            print mensaje

        Right (eventos, problemas) -> do
            putStrLn "Eventos de energía:"
            mapM_ print eventos

            putStrLn "Problemas de energía:"
            mapM_ print problemas

    putStrLn "\nResultados de tarjetas:"

    resultadoTarjetas <- leerTarjetasCSV (buscarAlias mapa) "..\\datos\\tarjetas.csv"

    case resultadoTarjetas of
        Left mensaje ->
            print mensaje

        Right (eventos, problemas) -> do
            putStrLn "Eventos de tarjetas:"
            mapM_ print eventos

            putStrLn "Problemas de tarjetas:"
            mapM_ print problemas

    putStrLn "\nPersonal de HALLEY-7:"

    resultadoPersonal <- leerPersonalCSV "..\\datos\\personal.csv"

    case resultadoPersonal of
        Left mensaje ->
            print mensaje

        Right personas ->
            mapM_ print personas

procesarLinea mapa numero texto =
    let campos = T.splitOn ";" texto

        identificador =
            "raw-bitacora-" <> T.pack (show numero)

        registro =
            Crudo identificador "bitacora" numero texto

    in bitacora (buscarAlias mapa) registro campos
