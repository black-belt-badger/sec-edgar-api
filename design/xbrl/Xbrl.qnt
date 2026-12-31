module Xbrl {
  type Decimal = { coefficient: str, exponent: int }
  type Measurement = { period: str, start: str, end: str, value: Decimal }
  type Provenance = { accession: str, filed: str, form: str, year: int, fiscal: str, frame: str }
  type Observation = { measurement: Measurement, provenance: Provenance }
  type Group = { taxonomy: str, tag: str, unit: str, observations: List[Observation] }
  type FrameRow = { cik: int, accession: str, entity: str, measurement: Measurement }
  type Result = { kind: str, routeSuffix: List[str], unit: str, count: List[int],
    groups: List[Group], rows: List[FrameRow] }

  var input: str
  var done: bool
  var result: Result

  pure val conceptCases = Set("concept-units", "concept-cik", "concept-taxonomy", "concept-tag")
  pure val factsCases = Set("facts-groups", "facts-cik")
  pure val frameCases = Set("frame-count", "frame-shared-date", "frame-ratio-wire", "frame-ratio-payload",
    "frame-taxonomy", "frame-tag", "frame-unit", "frame-period")
  pure val grammar = Map(
    "CY0000" -> [67, 89, 48, 48, 48, 48],
    "CY9999" -> [67, 89, 57, 57, 57, 57],
    "CY0000Q1" -> [67, 89, 48, 48, 48, 48, 81, 49],
    "CY9999Q2I" -> [67, 89, 57, 57, 57, 57, 81, 50, 73],
    "CY0000Q3" -> [67, 89, 48, 48, 48, 48, 81, 51],
    "CY9999Q4I" -> [67, 89, 57, 57, 57, 57, 81, 52, 73],
    "" -> [],
    "cy2024" -> [99, 121, 50, 48, 50, 52],
    "CY202" -> [67, 89, 50, 48, 50],
    "CY02024" -> [67, 89, 48, 50, 48, 50, 52],
    "CY２０２４" -> [67, 89, 65298, 65296, 65298, 65300],
    "CY2024I" -> [67, 89, 50, 48, 50, 52, 73],
    "CY2024Q0" -> [67, 89, 50, 48, 50, 52, 81, 48],
    "CY2024Q5" -> [67, 89, 50, 48, 50, 52, 81, 53],
    "CY2024Q1i" -> [67, 89, 50, 48, 50, 52, 81, 49, 105],
    "CY2024Q4II" -> [67, 89, 50, 48, 50, 52, 81, 52, 73, 73],
  )
  pure val cases = conceptCases.union(factsCases).union(frameCases).union(grammar.keys())

  pure def emptyResult(kind: str): Result =
    { kind: kind, routeSuffix: [], unit: "", count: [], groups: [], rows: [] }

  action begin(id: str): bool = all {
    cases.contains(id), input' = id, done' = false, result' = emptyResult("Pending"),
  }
  action conceptUnitsInit = begin("concept-units")
  action conceptCikInit = begin("concept-cik")
  action conceptTaxonomyInit = begin("concept-taxonomy")
  action factsGroupsInit = begin("facts-groups")
  action factsCikInit = begin("facts-cik")
  action fifthQuarterInit = begin("CY2024Q5")
  action trailingInit = begin("CY2024Q4II")
  action frameUnitInit = begin("frame-unit")
  action ratioInit = begin("frame-ratio-wire")
  action countInit = begin("frame-count")
  action sharedDateInit = begin("frame-shared-date")
  pure val witnesses = Set("concept-units", "concept-cik", "concept-taxonomy", "facts-groups",
    "facts-cik", "CY2024Q5", "CY2024Q4II", "frame-unit", "frame-ratio-wire",
    "frame-count", "frame-shared-date")
  action otherCasesInit = {
    nondet id = cases.exclude(witnesses).oneOf()
    begin(id)
  }
  action init = any {
    otherCasesInit, conceptUnitsInit, conceptCikInit, conceptTaxonomyInit, factsGroupsInit,
    factsCikInit, fifthQuarterInit, trailingInit, frameUnitInit, ratioInit, countInit, sharedDateInit,
  }

  pure val balance = "2024-09-29"
  pure val signed = { coefficient: "-987654321098765432109", exponent: -20 }
  pure val noProvenance = { accession: "", filed: "", form: "", year: 0, fiscal: "", frame: "" }
  pure val complete = { accession: "later", filed: "2025-11-14", form: "10-K",
    year: 2024, fiscal: "FY", frame: "CY2024Q3I" }
  pure val partial = { ...noProvenance, accession: "earlier" }

  pure def whole(coefficient: str): Decimal = { coefficient: coefficient, exponent: 0 }
  pure def measure(start: str, end: str, value: Decimal, fault: str): Measurement =
    if (start == "") { period: "Instant", start: "", end: end, value: value }
    else if (fault == "swap-dates") { period: "Duration", start: end, end: start, value: value }
    else { period: "Duration", start: start, end: end,
      value: if (fault == "round-value") whole("-10") else value }

  pure def plain(value: Decimal): Observation =
    { measurement: measure("", balance, value, ""), provenance: noProvenance }
  pure def group(taxonomy: str, tag: str, unit: str, observations: List[Observation]): Group =
    { taxonomy: taxonomy, tag: tag, unit: unit, observations: observations }

  pure def sameGroup(a: Group, b: Group): bool =
    a.taxonomy == b.taxonomy and a.tag == b.tag and a.unit == b.unit

  pure def concept(id: str, fault: str): Result = {
    val requestedCik = if (id == "concept-cik") 1058090 else 829224
    val taxonomy = if (id == "concept-taxonomy") "US-GAAP" else "us-gaap"
    val tag = if (id == "concept-tag") "assets" else "Assets"
    if (and {
      requestedCik == 829224 or fault == "ignore-cik",
      taxonomy == "us-gaap" or fault == "fold-taxonomy",
      tag == "Assets",
    }) {
      val later = { measurement: measure("2024-07-01", balance, signed, fault), provenance: complete }
      val earlier = { measurement: measure("", balance, whole("1"), ""),
        provenance: if (fault == "drop-provenance") noProvenance else partial }
      val usd = if (fault == "deduplicate") [later, earlier] else [later, earlier, earlier]
      { ...emptyResult("Success"), groups: [
        group("", "", "EUR", [plain(whole("2"))]), group("", "", "USD", usd),
      ] }
    } else emptyResult("InvalidPayload")
  }

  pure def facts(id: str, fault: str): Result = {
    val requestedCik = if (id == "facts-cik") 1058090 else 829224
    if (requestedCik == 829224 or fault == "ignore-cik") {
      val taxonomies = [
        { name: "ifrs-full", tags: [{ name: "Assets", units: [{ name: "USD", value: "4" }] }] },
        { name: "us-gaap", tags: [
          { name: "Assets", units: [{ name: "EUR", value: "" }, { name: "USD", value: "3" }] },
          { name: "Liabilities", units: [{ name: "USD", value: "5" }] },
        ] },
      ]
      val groups = taxonomies.foldl([], (allGroups, taxonomy) =>
        taxonomy.tags.foldl(allGroups, (tagGroups, tag) =>
          tag.units.foldl(tagGroups, (unitGroups, unit) => {
            val observations = if (unit.value == "") [] else [plain(whole(unit.value))]
            val key = if (fault == "merge-taxonomies") "" else taxonomy.name
            val incoming = group(key, tag.name, unit.name, observations)
            if (unitGroups.indices().exists(i => sameGroup(unitGroups[i], incoming)))
              unitGroups.foldl([], (groups, g) => groups.append(if (sameGroup(g, incoming))
              { ...g, observations: g.observations.concat(observations) } else g))
            else unitGroups.append(incoming)
          })))
      { ...emptyResult("Success"), groups: groups }
    } else emptyResult("InvalidPayload")
  }

  pure def validPeriod(code: List[int], fault: str): bool =
    if (code.length() < 6) false
    else {
      val suffix = code.slice(6, code.length())
      val maxQuarter = if (fault == "fifth-quarter") 53 else 52
      val suffixOk = if (suffix.length() == 0) true
        else if (suffix.length() == 1) false
        else and {
          suffix[0] == 81, suffix[1] >= 49, suffix[1] <= maxQuarter,
          if (suffix.length() == 2) true
          else suffix[2] == 73 and (suffix.length() == 3 or fault == "trailing"),
        }
      and {
        code[0] == 67, code[1] == 89,
        code.slice(2, 6).indices().forall(i => code[i + 2] >= 48 and code[i + 2] <= 57),
        suffixOk,
      }
    }

  pure def row(cik: int, accession: str, entity: str, measurement: Measurement): FrameRow =
    { cik: cik, accession: accession, entity: entity, measurement: measurement }

  pure def frame(id: str, fault: str): Result = {
    val ratio = Set("frame-ratio-wire", "frame-ratio-payload").contains(id)
    val suppliedUnit = if (id == "frame-ratio-wire") "USD-per-shares"
      else if (id == "frame-ratio-payload") "USD/shares" else "USD"
    val payloadUnit = if (suppliedUnit == "USD-per-shares") "USD/shares" else suppliedUnit
    val wireUnit = if (payloadUnit == "USD/shares" and fault != "wire-unit") "USD-per-shares" else payloadUnit
    val requestedTaxonomy = if (id == "frame-taxonomy") "ifrs-full" else "us-gaap"
    val reportedTag = if (ratio) "EarningsPerShareBasic" else "Assets"
    val requestedTag = if (id == "frame-tag") "AssetsCurrent" else reportedTag
    val requestedUnit = if (id == "frame-unit") "EUR" else payloadUnit
    val reportedUnit = if (ratio) "USD/shares" else "USD"
    val requestedPeriod = if (ratio or id == "frame-period") "CY2024Q3" else "CY2024Q3I"
    val reportedPeriod = if (ratio) "CY2024Q3" else "CY2024Q3I"
    val shared = id == "frame-shared-date"
    val reportedCount = if (ratio) [4907] else if (shared) [] else [5752]
    val rows = if (ratio) [
      row(829224, "0000829224-24-000057", "", measure("2024-07-01", balance, { coefficient: "8", exponent: -1 }, "")),
    ] else if (shared) [
      row(1058090, "chipotle", "", measure("", balance, whole("2"), "")),
      row(829224, "starbucks", "", measure("", balance, whole("1"), "")),
    ] else [
      row(829224, "0000829224-25-000114", "Starbucks Corporation", measure("", balance, whole("31339300000"), "")),
      row(1058090, "0001058090-24-000050", "CHIPOTLE MEXICAN GRILL, INC.",
        measure("", "2024-09-30", whole("9011670000"), "")),
    ]
    if (and {
      requestedTaxonomy == "us-gaap", requestedTag == reportedTag,
      requestedUnit == reportedUnit or fault == "ignore-unit",
      requestedPeriod == reportedPeriod,
    }) { ...emptyResult("Success"), routeSuffix: [wireUnit, requestedPeriod], unit: reportedUnit,
      count: if (fault == "derive-count") [rows.length()] else reportedCount,
      rows: if (fault == "join-date") rows.foldl([], (seen, r) =>
        if (seen.indices().exists(i => seen[i].measurement.end == r.measurement.end)) seen else seen.append(r))
      else rows,
    } else emptyResult("InvalidPayload")
  }

  action decide(fault: str): bool = all {
    input' = input, done' = true,
    result' = if (done) result
      else if (conceptCases.contains(input)) concept(input, fault)
      else if (factsCases.contains(input)) facts(input, fault)
      else if (frameCases.contains(input)) frame(input, fault)
      else if (validPeriod(grammar.get(input), fault))
        { ...emptyResult("Success"), routeSuffix: [input] }
      else emptyResult("InvalidPeriod"),
  }
  action step = decide("")
  action wrongCik = decide("ignore-cik")
  action wrongTaxonomy = decide("fold-taxonomy")
  action wrongDuplicates = decide("deduplicate")
  action wrongFacts = decide("merge-taxonomies")
  action wrongDates = decide("swap-dates")
  action wrongValue = decide("round-value")
  action wrongProvenance = decide("drop-provenance")
  action wrongQuarter = decide("fifth-quarter")
  action wrongTrailing = decide("trailing")
  action wrongEcho = decide("ignore-unit")
  action wrongWire = decide("wire-unit")
  action wrongCount = decide("derive-count")
  action wrongRows = decide("join-date")

  // Expected decoded payloads are written directly, independently of the
  // grouping, validation and measurement decisions above.
  pure def instant(end: str, coefficient: str): Measurement =
    { period: "Instant", start: "", end: end, value: whole(coefficient) }
  pure def duration(start: str, end: str, coefficient: str, exponent: int): Measurement =
    { period: "Duration", start: start, end: end, value: { coefficient: coefficient, exponent: exponent } }
  pure def observed(coefficient: str, provenance: Provenance): Observation =
    { measurement: instant("2024-09-29", coefficient), provenance: provenance }
  pure def expected(id: str): Result =
    if (id == "concept-units") {
      val earlier = observed("1", { ...noProvenance, accession: "earlier" })
      { ...emptyResult("Success"), groups: [
        group("", "", "EUR", [observed("2", noProvenance)]),
        group("", "", "USD", [
          { measurement: duration("2024-07-01", "2024-09-29", "-987654321098765432109", -20),
            provenance: { accession: "later", filed: "2025-11-14", form: "10-K",
              year: 2024, fiscal: "FY", frame: "CY2024Q3I" } },
          earlier, earlier,
        ]),
      ] }
    } else if (id == "facts-groups") {
      { ...emptyResult("Success"), groups: [
        group("ifrs-full", "Assets", "USD", [observed("4", noProvenance)]),
        group("us-gaap", "Assets", "EUR", []),
        group("us-gaap", "Assets", "USD", [observed("3", noProvenance)]),
        group("us-gaap", "Liabilities", "USD", [observed("5", noProvenance)]),
      ] }
    } else if (id == "frame-count") {
      { ...emptyResult("Success"), routeSuffix: ["USD", "CY2024Q3I"], unit: "USD", count: [5752], rows: [
        row(829224, "0000829224-25-000114", "Starbucks Corporation", instant("2024-09-29", "31339300000")),
        row(1058090, "0001058090-24-000050", "CHIPOTLE MEXICAN GRILL, INC.", instant("2024-09-30", "9011670000")),
      ] }
    } else if (id == "frame-shared-date") {
      { ...emptyResult("Success"), routeSuffix: ["USD", "CY2024Q3I"], unit: "USD", rows: [
        row(1058090, "chipotle", "", instant("2024-09-29", "2")),
        row(829224, "starbucks", "", instant("2024-09-29", "1")),
      ] }
    } else if (Set("frame-ratio-wire", "frame-ratio-payload").contains(id)) {
      { ...emptyResult("Success"), routeSuffix: ["USD-per-shares", "CY2024Q3"], unit: "USD/shares", count: [4907],
        rows: [row(829224, "0000829224-24-000057", "", duration("2024-07-01", "2024-09-29", "8", -1))] }
    } else if (Set("CY0000", "CY9999", "CY0000Q1", "CY9999Q2I", "CY0000Q3", "CY9999Q4I").contains(id)) {
      { ...emptyResult("Success"), routeSuffix: [id] }
    } else if (grammar.keys().contains(id)) emptyResult("InvalidPeriod")
    else emptyResult("InvalidPayload")

  val operationContract = not(done) or result == expected(input)
  val unfinished = not(done)
}
