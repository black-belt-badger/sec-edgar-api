-- | Identifiers and filing metadata for SEC EDGAR.
module SEC.Edgar
  ( Cik, parseCik, renderCik
  , Filing, accession, form, filedOn, documentUrl
  ) where

import Data.Text (Text)
import Data.Time.Calendar (Day)
import SEC.Edgar.Internal (Cik, Filing, parseCik, renderCik)
import qualified SEC.Edgar.Internal as Internal

-- The public accessors are ordinary functions so callers cannot use record
-- update to bypass the validation performed by the submissions decoder.

accession :: Filing -> Text
accession = Internal.accession

form :: Filing -> Text
form = Internal.form

filedOn :: Filing -> Day
filedOn = Internal.filedOn

documentUrl :: Filing -> Maybe Text
documentUrl = Internal.documentUrl
