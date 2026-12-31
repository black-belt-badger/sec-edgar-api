module CikTicker {
  // Two base-10 limbs keep every model integer within the TLC integer range.
  type CikNumber = { billions: int, remainder: int }
  type Result = { kind: str, digits: List[int], ciks: List[CikNumber] }
  type TextCase = { raw: List[int], expected: Result }
  type Row = { cik: CikNumber, ticker: List[int], required: bool }
  type LookupCase = { rows: List[Row], query: List[int], expected: Result }

  pure def outcome(kind: str): Result = { kind: kind, digits: [], ciks: [] }
  pure def digits(values: List[int]): List[int] =
    values.foldl([], (codes, digit) => codes.append(48 + digit))
  pure def rendered(codes: List[int]): Result = { ...outcome("Cik"), digits: codes }
  pure def textCase(raw: List[int], expected: Result): TextCase =
    { raw: raw, expected: expected }

  pure val rejected = outcome("RejectedCik")
  pure val zeroes = digits([0,0,0,0,0,0,0,0,0,0])
  pure val one = rendered(digits([0,0,0,0,0,0,0,0,0,1]))
  pure val two = rendered(digits([0,0,0,0,0,0,0,0,0,2]))
  pure val suffix = rendered(digits([0,0,0,1,0,2,0,3,0,0]))
  pure val maxCik = digits([9,9,9,9,9,9,9,9,9,9])
  pure val textCases = Map(
    "empty" -> textCase([], rejected),
    "zero" -> textCase(digits([0]), rejected),
    "padded-zero" -> textCase(zeroes, rejected),
    "one" -> textCase(digits([1]), one),
    "two" -> textCase(digits([2]), two),
    "two-padded" -> textCase(digits([0,0,0,0,0,0,0,0,0,2]), two),
    "suffix" -> textCase(digits([1,0,2,0,3,0,0]), suffix),
    "suffix-padded" -> textCase(digits([0,0,0,1,0,2,0,3,0,0]), suffix),
    "eleven-leading-zero" -> textCase(digits([0,0,0,0,0,0,0,0,0,0,2]), rejected),
    "eleven-nonzero" -> textCase(maxCik.append(57), rejected),
    "max-text" -> textCase(maxCik, rendered(maxCik)),
    "colon" -> textCase([49,58], rejected),
    "non-ascii-digit" -> textCase([49,1634], rejected) // 1 followed by Arabic-Indic 2
  )

  pure def number(billions: int, remainder: int): CikNumber =
    { billions: billions, remainder: remainder }
  pure def small(cik: int): CikNumber = number(0, cik)
  pure val maximum = number(9, 999999999)
  pure def row(cik: int, ticker: List[int]): Row =
    { cik: small(cik), ticker: ticker, required: true }
  pure def lookupCase(rows: List[Row], query: List[int], expected: Result): LookupCase =
    { rows: rows, query: query, expected: expected }
  pure def matched(kind: str, ciks: List[CikNumber]): Result = { ...outcome(kind), ciks: ciks }
  pure def unique(cik: CikNumber): Result = matched("UniqueMatch", [cik])
  pure val invalid = outcome("InvalidPayload")
  pure val absent = outcome("NoMatch")
  pure def numericCase(cik: CikNumber, expected: Result): LookupCase =
    lookupCase([{ cik: cik, ticker: [65], required: true }], [97], expected) // A queried as a
  pure val numericCases = Map(
    "numeric-negative" -> numericCase(number(-1, 999999999), invalid),
    "numeric-zero" -> numericCase(small(0), invalid),
    "numeric-minimum" -> numericCase(small(1), unique(small(1))),
    "numeric-maximum" -> numericCase(maximum, unique(maximum)),
    "numeric-overflow" -> numericCase(number(10, 0), invalid)
  )

  // Code points are the model's decoded symbols. Each row remains a list
  // entry even when two rows have the same ticker and CIK.
  pure val upperDot = [66,82,75,46,66] // BRK.B
  pure val lowerDot = [98,114,107,46,98] // brk.b
  pure val lowerDash = [98,114,107,45,98] // brk-b
  pure val key = row(7, upperDot)
  pure val collision = [key, row(8, lowerDot), row(7, lowerDot), row(9, [66,82,75,45,66])]
  pure val edges = [row(7, [64,65,90,91,196])] // @AZ[Ä
  pure val malformed = { ...row(8, [66]), required: false } // B, bad required field
  pure val tickerCases = Map(
    "empty-catalogue" -> lookupCase([], lowerDot, absent),
    "ascii-edges" -> lookupCase(edges, [64,97,122,91,196], unique(small(7))),
    "punctuation-before-a" -> lookupCase(edges, [96,97,122,91,196], absent),
    "punctuation-after-z" -> lookupCase(edges, [64,97,122,123,196], absent),
    "non-ascii-case" -> lookupCase(edges, [64,97,122,91,228], absent),
    "punctuation-key" -> lookupCase(collision, lowerDash, unique(small(9))),
    "prefix" -> lookupCase(collision, [98,114,107], absent),
    "leading-space" -> lookupCase(collision, [32].concat(lowerDot), absent),
    "trailing-space" -> lookupCase(collision, lowerDot.append(32), absent),
    "duplicate-cik" -> lookupCase([key, row(7, lowerDot)], lowerDot, unique(small(7))),
    "distinct-ciks" -> lookupCase(collision, [66,114,75,46,98], matched("AmbiguousMatch", [small(7),small(8)])),
    "malformed-required" -> lookupCase([key, malformed], lowerDot, invalid)
  )
  pure def lookupInput(caseId: str): LookupCase =
    if (numericCases.keys().contains(caseId)) numericCases.get(caseId) else tickerCases.get(caseId)

  pure def parse(raw: List[int]): Result =
    if (raw.length() == 0 or raw.length() > 10
        or raw.select(code => code < 48 or code > 57).length() != 0) rejected
    else {
      val canonical = raw.foldl([], (codes, code) =>
        if (codes.length() == 0 and code == 48) codes else codes.append(code))
      if (canonical.length() == 0) rejected
      else rendered(zeroes.slice(0, 10 - canonical.length()).concat(canonical))
    }

  pure def foldAscii(keyCodes: List[int], upper: int): List[int] =
    keyCodes.foldl([], (codes, code) =>
      codes.append(if (65 <= code and code <= upper) code + 32 else code))

  pure def atMost(left: CikNumber, right: CikNumber): bool =
    left.billions < right.billions or (left.billions == right.billions and left.remainder <= right.remainder)

  pure def validRow(issuer: Row, maxValue: CikNumber): bool =
    issuer.required and atMost(small(1), issuer.cik) and atMost(issuer.cik, maxValue)

  pure def classify(candidates: List[CikNumber]): Result =
    if (candidates.length() == 0) absent
    else if (candidates.length() == 1) matched("UniqueMatch", candidates)
    else matched("AmbiguousMatch", candidates)

  pure def matches(sample: LookupCase, upper: int): List[Row] =
    sample.rows.select(issuer => foldAscii(issuer.ticker, upper) == foldAscii(sample.query, upper))

  pure def lookup(sample: LookupCase, upper: int, maxValue: CikNumber): Result =
    if (sample.rows.select(issuer => not(validRow(issuer, maxValue))).length() != 0) invalid
    else {
      val candidates = matches(sample, upper).foldl(Set(), (ciks, issuer) => ciks.union(Set(issuer.cik)))
      // Stable trace representation of a set, using the finite issuer domain.
      classify([small(1), small(7), small(8), small(9), maximum].select(cik => candidates.contains(cik)))
    }

  var id: str
  var done: bool
  var result: Result

  action init = {
    nondet chosen = textCases.keys().union(numericCases.keys()).union(tickerCases.keys()).oneOf()
    all { id' = chosen, done' = false, result' = outcome("Pending") }
  }

  action finish(answer: Result): bool = all {
    id' = id,
    done' = true,
    result' = if (done) result else answer,
  }

  action step =
    if (textCases.keys().contains(id)) finish(parse(textCases.get(id).raw))
    else finish(lookup(lookupInput(id), 90, maximum))

  val textNormalization = if (done and textCases.keys().contains(id))
    result == textCases.get(id).expected else true
  val numericBoundary = if (done and numericCases.keys().contains(id))
    result == numericCases.get(id).expected else true
  val tickerLookup = if (done and tickerCases.keys().contains(id))
    result == tickerCases.get(id).expected else true

  // Each false invariant witnesses a reachable terminal case on step.
  val noRawWidthTrigger = not(done and id == "eleven-leading-zero")
  val noSuffixTrigger = not(done and id == "suffix-padded")
  val noNumericMaximumTrigger = not(done and id == "numeric-maximum")
  val noFoldZTrigger = not(done and id == "ascii-edges")
  val noPrefixTrigger = not(done and id == "prefix")
  val noDuplicateTrigger = not(done and id == "duplicate-cik")
  val noDistinctTrigger = not(done and id == "distinct-ciks")
  val noMalformedTrigger = not(done and id == "malformed-required")

  action wrongRawWidth = if (id == "eleven-leading-zero")
    finish(parse(textCases.get(id).raw.slice(1, 11))) else step
  action wrongSuffix = if (id == "suffix-padded") {
    val parsed = parse(textCases.get(id).raw)
    finish(rendered(parsed.digits.slice(0, 9).append(49)))
  } else step
  action wrongNumericMaximum = if (id == "numeric-maximum")
    finish(lookup(lookupInput(id), 90, number(9, 999999998))) else step
  action wrongFoldZ = if (id == "ascii-edges")
    finish(lookup(lookupInput(id), 89, maximum)) else step
  action wrongPrefix = if (id == "prefix") {
    val sample = lookupInput(id)
    val prefixes = sample.rows.foldl([], (rows, issuer) =>
      rows.append({ ...issuer, ticker: issuer.ticker.slice(0, sample.query.length()) }))
    finish(lookup({ ...sample, rows: prefixes }, 90, maximum))
  } else step
  action wrongDuplicate = if (id == "duplicate-cik")
    finish(classify(matches(lookupInput(id), 90).foldl([], (ciks, issuer) => ciks.append(issuer.cik))))
    else step
  action wrongDistinct = if (id == "distinct-ciks")
    finish(classify(lookup(lookupInput(id), 90, maximum).ciks.slice(0, 1))) else step
  action wrongMalformed = if (id == "malformed-required") {
    val sample = lookupInput(id)
    finish(lookup({ ...sample, rows: sample.rows.select(issuer => issuer.required) }, 90, maximum))
  } else step
}
