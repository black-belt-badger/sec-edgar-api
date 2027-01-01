-- | Identifiers and filing metadata for SEC EDGAR.
--
-- Use 'parseCik' before preparing an operation in "SEC.Edgar.Operations".
-- The Submissions decoders construct opaque 'Filing' values from recent or
-- historical rows. Use these accessors to select a filing and read its archive URL.
-- For HTTPS execution and document retrieval, follow the
-- <https://github.com/black-belt-badger/sec-edgar-client/blob/7464fb8366f0f94af82d319667646ec65ef9d1ad/manual/read-filing.md#read-the-first-available-8-k Client filing walkthrough>.
--
-- In this source preview, see @derived\/user\/index.md@ for offline tasks and
-- @derived\/developer\/index.md@ for declaration owners. Hosted preview pending.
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

-- | Archive URL from a validated filename, with recorded index corrections
-- for five legacy filings. A candidate URL does not establish availability.
-- An empty filename yields 'Nothing'. For other rows displaying @0001.txt@,
-- use @preparePrimaryDocumentIndex@ in "SEC.Edgar.Operations" to verify the link.
documentUrl :: Filing -> Maybe Text
documentUrl = Internal.documentUrl
