{-# LANGUAGE OverloadedStrings #-}

module Normalizar where

import qualified Data.Text as T
import Data.Time
import Data.Time.Clock.POSIX (posixSecondsToUTCTime)
import Text.Read (readMaybe)

epochUTC :: String -> Maybe UTCTime
epochUTC s =
    posixSecondsToUTCTime . fromInteger <$> (readMaybe s :: Maybe Integer)

horaMinuto :: Day -> T.Text -> Maybe UTCTime
horaMinuto dia texto = do
    hora <- parseTimeM True defaultTimeLocale "%H:%M"
        (T.unpack (T.replace "." ":" texto))
    pure (UTCTime dia (timeOfDayToTime hora))

moduloNormalizado :: T.Text -> T.Text
moduloNormalizado = T.replace "_" "-" . T.strip
