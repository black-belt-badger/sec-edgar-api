module DocumentIndex {
  type Accession = { number: str, folder: str, indexFile: str, primaryFile: str, textFile: str }
  type Filing = { issuer: str, acc: Accession, form: str, primary: List[str] }
  type Participant = { displayed: str, linked: str }
  type Target = { owner: str, folder: str, filename: str }
  type PrimaryRow = { sequence: int, form: str, label: str, target: Target }
  type CompleteRow = { described: bool, label: str, target: Target, size: List[int] }
  type Result = { kind: str, accession: str, request: List[str], target: List[str], size: List[int] }

  var input: str
  var done: bool
  var result: Result

  pure val filingCases = Set("ordinary", "nested", "blank", "short-prefix", "short-year",
    "short-serial", "extra-field", "nonascii-accession", "invalid-segment", "ownership",
    "ownership-accession", "ownership-form", "ownership-name", "ownership-issuer")
  pure val primaryCases = Set("primary-prefixed", "primary-plain", "primary-owner",
    "primary-no-sequence", "primary-duplicate", "primary-form", "primary-label", "primary-header",
    "primary-participant", "primary-company-link", "primary-folder", "primary-filename")
  pure val completeCases = Set("complete-flat", "complete-nested", "complete-partial",
    "complete-header", "complete-participant", "complete-filename", "complete-missing",
    "complete-duplicate", "size-one", "size-max", "size-padded", "size-zero", "size-wide",
    "size-nonascii", "size-empty")
  pure val primaryEnvelope = Set("primary-no-accession", "primary-two-accessions",
    "primary-no-table", "primary-two-tables", "primary-no-headings", "primary-two-headings",
    "primary-wrong-columns", "primary-bad-utf8")
  pure val completeEnvelope = Set("complete-no-accession", "complete-two-accessions",
    "complete-no-table", "complete-two-tables", "complete-no-headings", "complete-two-headings",
    "complete-wrong-columns", "complete-bad-utf8")
  pure val cases = filingCases.union(primaryCases).union(completeCases)
    .union(primaryEnvelope).union(completeEnvelope)

  pure def outcome(kind: str, accession: str, request: List[str], target: List[str], digits: List[int]): Result =
    { kind: kind, accession: accession, request: request, target: target, size: digits }
  pure val pending = outcome("Pending", "", [], [], [])
  pure val invalidFiling = outcome("InvalidPayload", "", [], [], [])

  action begin(id: str): bool = all {
    cases.contains(id), input' = id, done' = false, result' = pending,
  }
  action nonasciiInit = begin("nonascii-accession")
  action correctionInit = begin("ownership-form")
  action subjectInit = begin("ownership")
  action primaryDuplicateInit = begin("primary-duplicate")
  action primaryParticipantInit = begin("primary-company-link")
  action partialInit = begin("complete-partial")
  action independentInit = begin("complete-flat")
  action completeDuplicateInit = begin("complete-duplicate")
  action wideInit = begin("size-wide")
  action headingsInit = begin("primary-two-headings")
  action encodingInit = begin("complete-bad-utf8")
  action zeroInit = begin("size-zero")
  pure val witnesses = Set("primary-two-headings", "complete-bad-utf8", "nonascii-accession", "ownership-form", "ownership", "primary-duplicate",
    "primary-company-link", "complete-partial", "complete-flat", "complete-duplicate", "size-wide", "size-zero")
  action otherCasesInit = {
    nondet id = cases.exclude(witnesses).oneOf()
    begin(id)
  }
  action init = any {
    otherCasesInit, nonasciiInit, correctionInit, subjectInit, primaryDuplicateInit, primaryParticipantInit,
    partialInit, independentInit, completeDuplicateInit, wideInit, zeroInit, headingsInit, encodingInit,
  }

  pure val subject = { number: "0000017283-01-000271", folder: "000001728301000271",
    indexFile: "0000017283-01-000271-index.htm", primaryFile: "0000017283-01-000271-0001.txt",
    textFile: "0000017283-01-000271.txt" }
  pure val nearby = { number: "0000017283-01-000272", folder: "000001728301000272",
    indexFile: "0000017283-01-000272-index.htm", primaryFile: "0000017283-01-000272-0001.txt",
    textFile: "0000017283-01-000272.txt" }
  pure val proxy = { number: "0001032210-99-001374", folder: "000103221099001374",
    indexFile: "", primaryFile: "", textFile: "" }
  pure val blank = { number: "0000000000-00-000000", folder: "000000000000000000",
    indexFile: "", primaryFile: "", textFile: "" }
  pure val legacy = { number: "0000021344-00-000024", folder: "000002134400000024",
    indexFile: "0000021344-00-000024-index.htm", primaryFile: "0000021344-00-000024-0001.txt",
    textFile: "0000021344-00-000024.txt" }
  pure val newer = { number: "0000021344-00-000025", folder: "000002134400000025",
    indexFile: "0000021344-00-000025-index.htm", primaryFile: "0000021344-00-000025-0001.txt",
    textFile: "0000021344-00-000025.txt" }
  pure val flat = { number: "0000021344-96-000006", folder: "000002134496000006",
    indexFile: "0000021344-96-000006-index.htm", primaryFile: "", textFile: "0000021344-96-000006.txt" }

  pure val ownership = { issuer: "829224", acc: subject, form: "SC 13G/A", primary: ["0001.txt"] }
  pure val legacyFiling = { issuer: "21344", acc: legacy, form: "10-Q", primary: ["0001.txt"] }
  pure val blankFiling = { issuer: "829224", acc: blank, form: "10-K", primary: [] }
  pure val named = { issuer: "789019", acc: proxy, form: "DEF 14A", primary: ["0001032210-99-001374-d1.html"] }
  pure def indexPath(f: Filing, issuer: str): List[str] = [issuer, f.acc.folder, f.acc.indexFile]
  pure def targetPath(t: Target): List[str] =
    if (t.folder == "") [t.owner, t.filename] else [t.owner, t.folder, t.filename]
  pure def asciiDigit(c: int): bool = c >= 48 and c <= 57

  pure def filing(id: str, fault: str): Result = {
    // All unlisted code points in the width cases are ASCII digits.
    val widths = if (id == "short-prefix") [9, 2, 6]
      else if (id == "short-year") [10, 1, 6]
      else if (id == "short-serial") [10, 2, 5]
      else if (id == "extra-field") [10, 2, 6, 1] else [10, 2, 6]
    val lastCode = if (id == "nonascii-accession") 65297 else 48
    val f = if (id == "ordinary") named
      else if (id == "nested") { ...named, primary: ["nested", "file.htm"] }
      else if (id == "invalid-segment") { ...named, primary: ["..", "elsewhere"] }
      else if (id == "ownership") ownership
      else if (id == "ownership-accession") { ...ownership, acc: nearby }
      else if (id == "ownership-form") { ...ownership, form: "SC 13G" }
      else if (id == "ownership-name") { ...ownership, primary: ["other.txt"] }
      else if (id == "ownership-issuer") { ...ownership, issuer: "123" }
      else if (id == "nonascii-accession")
        { ...blankFiling, acc: { ...blank, number: "0000000000-00-00000１" } }
      else blankFiling
    if (widths != [10, 2, 6] or (not(asciiDigit(lastCode)) and fault != "skip-ascii")) invalidFiling
    else if (f.primary.indices().exists(i => f.primary[i] == "..")) invalidFiling
    else {
      val corrected = f.issuer == "829224" and f.acc.number == subject.number
        and (f.form == "SC 13G/A" or fault == "ignore-correction-form") and f.primary == ["0001.txt"]
      val target = if (corrected) ["17283", f.acc.folder, f.acc.primaryFile]
        else if (f.primary == []) [] else [f.issuer, f.acc.folder].concat(f.primary)
      val request = if (f.primary == ["0001.txt"])
        indexPath(f, if (corrected and fault == "request-owner") "17283" else f.issuer) else []
      outcome("Filing", f.acc.number, request, target, [])
    }
  }

  pure def participant(cik: str): Participant = { displayed: cik, linked: cik }
  pure def advertised(ps: List[Participant], cik: str, fault: str): bool =
    ps.indices().exists(i => ps[i].displayed == cik and
      (ps[i].linked == cik or fault == "ignore-company-link"))
  pure def unique(count: int, fault: str): bool =
    count == 1 or (count > 1 and fault == "choose-first")

  // Cardinalities after tokenization. A missing table and a missing
  // header row are separate observations even when both prevent selection.
  pure def envelope(id: str, fault: str): bool = {
    val headers = if (Set("primary-no-accession", "complete-no-accession").contains(id)) 0
      else if (Set("primary-two-accessions", "complete-two-accessions").contains(id)) 2 else 1
    val tables = if (Set("primary-no-table", "complete-no-table").contains(id)) 0
      else if (Set("primary-two-tables", "complete-two-tables").contains(id)) 2 else 1
    val headings = if (Set("primary-no-headings", "complete-no-headings").contains(id)) 0
      else if (Set("primary-two-headings", "complete-two-headings").contains(id)) 2 else 1
    val utf8 = not(Set("primary-bad-utf8", "complete-bad-utf8").contains(id))
    val columns = not(Set("primary-wrong-columns", "complete-wrong-columns").contains(id))
    and {
      utf8 or fault == "ignore-encoding", columns,
      headers == 1, tables == 1, unique(headings, fault),
    }
  }

  pure def primaryIndex(id: str, fault: str): Result = {
    val subjectCase = id == "primary-owner" or primaryEnvelope.contains(id)
    val f = if (subjectCase) ownership
      else if (Set("primary-prefixed", "primary-plain").contains(id)) { ...legacyFiling, acc: newer }
      else legacyFiling
    val header = if (id == "primary-header") "0000021344-00-000023" else f.acc.number
    val owner = if (subjectCase) "17283" else if (id == "primary-participant") "7" else f.issuer
    val ps = if (subjectCase) [participant("17283"), participant("829224")]
      else if (id == "primary-company-link") [{ displayed: "21344", linked: "7" }]
      else [participant(f.issuer)]
    val t = { owner: owner,
      folder: if (id == "primary-folder") "000002134400000023" else f.acc.folder,
      filename: if (id == "primary-plain") "0001.txt"
        else if (id == "primary-filename") "0000021344-00-000024-0002.txt" else f.acc.primaryFile }
    val first = { sequence: if (id == "primary-no-sequence") 8 else 1,
      form: if (id == "primary-form") "EX-99" else f.form,
      label: if (id == "primary-label") "unrelated" else "0001.txt", target: t }
    val exhibit = { sequence: if (id == "primary-duplicate") 1 else 2, form: "EX-12",
      label: "0002.txt", target: { ...t, filename: "0000021344-00-000024-0002.txt" } }
    val rows = if (subjectCase) [first] else [first, exhibit]
    val candidates = rows.foldl([], (selected, r) =>
      if (r.sequence == 1) selected.append(r) else selected)
    val request = indexPath(f, f.issuer)
    val rejected = outcome("InvalidPayload", "", request, [], [])
    if (not(envelope(id, fault)) or header != f.acc.number or not(advertised(ps, f.issuer, fault)) or
        not(unique(candidates.length(), fault))) rejected
    else {
      val r = candidates[0]
      if (r.form == f.form and r.label == "0001.txt" and advertised(ps, r.target.owner, fault)
          and r.target.folder == f.acc.folder
          and Set("0001.txt", f.acc.primaryFile).contains(r.target.filename))
        outcome("Primary", f.acc.number, request, targetPath(r.target), [])
      else rejected
    }
  }

  pure val zeros = [48, 48, 48, 48, 48, 48, 48, 48, 48, 48, 48, 48, 48, 48, 48, 48, 48, 48, 48]
  pure def sizeCodes(id: str): List[int] =
    if (id == "size-one") [49]
    else if (id == "size-max") zeros.foldl([], (codes, _) => codes.append(57))
    else if (id == "size-padded") [48, 48, 48, 49]
    else if (id == "size-zero") [48]
    else if (id == "size-wide") zeros.append(49)
    else if (id == "size-nonascii") [65297]
    else if (id == "size-empty") []
    else if (Set("complete-flat", "complete-partial").contains(id)) [53, 50, 56, 48, 49, 51]
    else [57, 53, 55, 49]

  pure def completeIndex(id: str, fault: str): Result = {
    val flatPath = Set("complete-flat", "complete-partial").contains(id)
    val f = if (flatPath) { ...blankFiling, issuer: "21344", acc: flat, form: "10-K405" }
      else if (id == "complete-nested" or completeEnvelope.contains(id)) ownership else { ...ownership, primary: [] }
    val status = if (id == "complete-partial") 206 else 200
    val header = if (id == "complete-header") "0000017283-01-000270" else f.acc.number
    val ps = if (flatPath) [participant("21344")] else [participant("17283"), participant("829224")]
    val t = { owner: if (flatPath) "21344" else if (id == "complete-participant") "99999" else "17283",
      folder: if (flatPath) "" else f.acc.folder,
      filename: if (id == "complete-filename") "0000017283-01-000270.txt" else f.acc.textFile }
    val row = { described: id != "complete-missing", label: t.filename, target: t, size: sizeCodes(id) }
    val archive = { described: id == "complete-duplicate",
      label: "0000017283-01-000271.zip", target: { ...t, filename: "0000017283-01-000271.zip" }, size: [] }
    val rows = [row, archive]
    val candidates = rows.foldl([], (selected, r) => if (r.described) selected.append(r) else selected)
    val request = indexPath(f, f.issuer)
    val rejected = outcome("InvalidPayload", "", request, [], [])
    if (and {
      status == 200 or fault == "allow-partial",
      f.primary != [] or fault != "require-primary",
      envelope(id, fault), header == f.acc.number, advertised(ps, f.issuer, fault), unique(candidates.length(), fault),
    }) {
      val r = candidates[0]
      val digits = r.size.foldl([], (ds, c) =>
        if (ds == [] and c == 48) ds else ds.append(c - 48))
      val validSize = r.size.length() >= 1 and r.size.length() <= (if (fault == "allow-wide") 20 else 19)
        and r.size.indices().forall(i => asciiDigit(r.size[i])) and (digits != [] or fault == "allow-zero")
      if (and {
        advertised(ps, r.target.owner, fault), r.label == f.acc.textFile, r.target.filename == f.acc.textFile,
        Set("", f.acc.folder).contains(r.target.folder), validSize,
      }) outcome("Complete", f.acc.number, request, targetPath(r.target), if (digits == []) [0] else digits)
      else rejected
    } else rejected
  }

  action decide(fault: str): bool = all {
    input' = input, done' = true,
    result' = if (done) result else if (filingCases.contains(input)) filing(input, fault)
      else if (primaryCases.contains(input) or primaryEnvelope.contains(input)) primaryIndex(input, fault)
      else completeIndex(input, fault),
  }
  action step = decide("")
  action wrongAscii = decide("skip-ascii")
  action wrongCorrection = decide("ignore-correction-form")
  action wrongRequest = decide("request-owner")
  action wrongUniqueness = decide("choose-first")
  action wrongCompanyLink = decide("ignore-company-link")
  action wrongStatus = decide("allow-partial")
  action wrongPrimaryDependency = decide("require-primary")
  action wrongWidth = decide("allow-wide")
  action wrongEncoding = decide("ignore-encoding")
  action wrongZero = decide("allow-zero")

  // Read expected suffixes directly from the offline outcomes, independent of evidence selection.
  pure val subjectRequest = ["829224", "000001728301000271", "0000017283-01-000271-index.htm"]
  pure val subjectTarget = ["17283", "000001728301000271", "0000017283-01-000271-0001.txt"]
  pure val completeTarget = ["17283", "000001728301000271", "0000017283-01-000271.txt"]
  pure val flatRequest = ["21344", "000002134496000006", "0000021344-96-000006-index.htm"]
  pure val newRequest = ["21344", "000002134400000025", "0000021344-00-000025-index.htm"]
  pure val legacyRequest = ["21344", "000002134400000024", "0000021344-00-000024-index.htm"]

  pure def expected(id: str): Result =
    if (id == "ordinary") outcome("Filing", "0001032210-99-001374", [], ["789019", "000103221099001374", "0001032210-99-001374-d1.html"], [])
    else if (id == "nested") outcome("Filing", "0001032210-99-001374", [], ["789019", "000103221099001374", "nested", "file.htm"], [])
    else if (id == "blank") outcome("Filing", "0000000000-00-000000", [], [], [])
    else if (id == "ownership") outcome("Filing", "0000017283-01-000271", subjectRequest, subjectTarget, [])
    else if (id == "ownership-accession") outcome("Filing", "0000017283-01-000272",
      ["829224", "000001728301000272", "0000017283-01-000272-index.htm"], ["829224", "000001728301000272", "0001.txt"], [])
    else if (id == "ownership-form") outcome("Filing", "0000017283-01-000271", subjectRequest, ["829224", "000001728301000271", "0001.txt"], [])
    else if (id == "ownership-name") outcome("Filing", "0000017283-01-000271", [], ["829224", "000001728301000271", "other.txt"], [])
    else if (id == "ownership-issuer") outcome("Filing", "0000017283-01-000271",
      ["123", "000001728301000271", "0000017283-01-000271-index.htm"], ["123", "000001728301000271", "0001.txt"], [])
    else if (id == "primary-owner") outcome("Primary", "0000017283-01-000271", subjectRequest, subjectTarget, [])
    else if (id == "primary-prefixed") outcome("Primary", "0000021344-00-000025", newRequest,
      ["21344", "000002134400000025", "0000021344-00-000025-0001.txt"], [])
    else if (id == "primary-plain") outcome("Primary", "0000021344-00-000025", newRequest, ["21344", "000002134400000025", "0001.txt"], [])
    else if (id == "complete-flat") outcome("Complete", "0000021344-96-000006", flatRequest, ["21344", "0000021344-96-000006.txt"], [5, 2, 8, 0, 1, 3])
    else if (id == "complete-nested") outcome("Complete", "0000017283-01-000271", subjectRequest, completeTarget, [9, 5, 7, 1])
    else if (Set("size-one", "size-padded").contains(id)) outcome("Complete", "0000017283-01-000271", subjectRequest, completeTarget, [1])
    else if (id == "size-max") outcome("Complete", "0000017283-01-000271", subjectRequest, completeTarget,
      [9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9])
    else if (id == "complete-partial") outcome("InvalidPayload", "", flatRequest, [], [])
    else if (primaryCases.contains(id)) outcome("InvalidPayload", "", legacyRequest, [], [])
    else if (completeCases.contains(id) or primaryEnvelope.contains(id) or completeEnvelope.contains(id))
      outcome("InvalidPayload", "", subjectRequest, [], [])
    else invalidFiling

  val operationContract = not(done) or result == expected(input)
  val unfinished = not(done)
}
