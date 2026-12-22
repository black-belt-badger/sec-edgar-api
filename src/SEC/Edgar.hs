-- | Identifiers and filing metadata for SEC EDGAR.
--
-- Use 'parseCik' before preparing an operation in "SEC.Edgar.Operations".
-- The Submissions decoder constructs opaque 'Filing' values from the recent
-- rows. Use the accessors here to select a filing and read its archive URL.
-- For HTTPS execution and document retrieval, follow the
-- <https://github.com/black-belt-badger/sec-edgar-client/blob/7464fb8366f0f94af82d319667646ec65ef9d1ad/manual/read-filing.md#read-the-first-available-8-k Client filing walkthrough>.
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

-- | SEC submission accession including its two hyphens.
accession :: Filing -> Text
accession = Internal.accession

-- | The form as reported by the SEC, including any amendment suffix.
form :: Filing -> Text
form = Internal.form

-- | The filing date from @filingDate@.
filedOn :: Filing -> Day
filedOn = Internal.filedOn

-- | Validated HTTPS URL for the primary document. An empty primary document
-- in the recent row yields 'Nothing'.
documentUrl :: Filing -> Maybe Text
documentUrl = Internal.documentUrl
