module CompleteSubmission {
  type Header = { document: str, header: str, reported: str, count: int }
  type Document = { sequence: int, form: str, filename: List[str], description: List[str],
    wrapped: List[str], payload: List[str] }
  type Result = { kind: str, diagnostic: str, body: List[str], documents: List[Document],
    selected: List[Document] }
  type Collection = { error: str, open: List[str], documents: List[Document] }

  var input: str
  var done: bool
  var result: Result

  pure val fetchCases = Set("fetch-status", "fetch-partial", "fetch-short", "fetch-long",
    "fetch-document", "fetch-header", "fetch-accession", "fetch-count", "fetch-opaque")
  pure val parseCases = Set("parse-order", "parse-count-short", "parse-count-long", "parse-duplicate",
    "parse-later", "parse-nested-document", "parse-unclosed-document", "parse-nested-text",
    "parse-unclosed-text", "parse-no-end")
  pure val sliceCases = Set("slice-exact", "slice-gap", "slice-signed-final", "slice-unsigned-final",
    "slice-signed-no-end", "slice-unsigned-end", "slice-trailing")
  pure val cases = fetchCases.union(parseCases).union(sliceCases)

  pure def output(kind: str, diagnostic: str): Result =
    { kind: kind, diagnostic: diagnostic, body: [], documents: [], selected: [] }
  pure val pending = output("Pending", "")
  pure val flat = "0000021344-96-000006"
  pure val foreign = "0000021344-96-000007"
  pure val indexedSize = 528013

  pure def headerError(expected: str, h: Header, fault: str): str =
    if (h.document != expected and fault != "skip-document") "unexpected SEC-DOCUMENT accession"
    else if (h.header != expected and fault != "skip-header") "missing SEC-HEADER"
    else if (h.reported != expected and fault != "skip-accession") "unexpected header accession"
    else if (h.count <= 0 and fault != "allow-zero") "decimal field out of range"
    else ""

  pure def body(h: Header, decodedLength: int): List[str] =
    [h.document, h.header, h.reported, if (h.count == 0) "count-zero" else "count-one",
      "opaque-00-ff", if (decodedLength < indexedSize) "space-fill-short"
        else if (decodedLength > indexedSize) "space-fill-long" else "space-fill"]

  pure def fetch(id: str, fault: str): Result = {
    val status = if (id == "fetch-status") 404 else if (id == "fetch-partial") 206 else 200
    val decodedLength = if (id == "fetch-status") 0 else if (id == "fetch-short") indexedSize - 1
      else if (id == "fetch-long") indexedSize + 1 else indexedSize
    val h = { document: if (id == "fetch-document") foreign else flat,
      header: if (id == "fetch-header") foreign else flat,
      reported: if (id == "fetch-accession") foreign else flat,
      count: if (id == "fetch-count") 0 else 1 }
    if ((status < 200 or status >= 300) and fault != "body-first") output("UnsuccessfulStatus", "404")
    else if ((status != 200 and fault != "allow-partial") or (decodedLength != indexedSize and fault != "ignore-size"))
      output("InvalidPayload", "incomplete submission response")
    else {
      val error = headerError(flat, h, fault)
      if (error != "") output("InvalidPayload", error)
      else if (fault == "require-enumeration") output("InvalidPayload", "expected DOCUMENT or end of submission")
      else { ...output("Bytes", ""), body: body(h, decodedLength) }
    }
  }

  pure val rawPayload = ["opaque-ff-crlf", "nul-lf", "dash-lf"]
  pure val afterText = ["blank-lf", "page-lf"]
  pure val openDocument = "document-crlf"
  pure val closeDocument = "indent-end-document-crlf"
  pure val openText = "text-crlf"
  pure val closeText = "indent-end-text-crlf"
  pure val metadata = ["ex-10-lf", "sequence-3-lf", "filename-lf", "description-lf"]
  pure val first = [openDocument, "ex-10-lf", "sequence-7-lf", openText]
    .concat(rawPayload).append(closeText).concat(afterText).append(closeDocument)
  pure def second(id: str): List[str] = {
    val documentFields = if (id == "parse-later") ["ex-10-lf", "filename-lf", "description-lf"]
      else metadata
    val prefix = [openDocument].concat(documentFields).append(openText)
    val payload = if (id == "parse-nested-text") [openText] else rawPayload
    val ending = if (id == "parse-unclosed-text") [closeDocument]
      else [closeText].concat(afterText).append(closeDocument)
    if (id == "parse-unclosed-document") [openDocument, "ex-10-lf"]
    else if (id == "parse-nested-document") ["document-lf"].concat(prefix).concat(payload).concat(ending)
    else prefix.concat(payload).concat(ending)
  }

  pure def has(lines: List[str], token: str): bool = lines.indices().exists(i => lines[i] == token)

  pure def block(c: Collection, fault: str): Collection = {
    val wrapped = c.open.append(closeDocument)
    // The metadata vocabulary is finite and only includes the fields used below.
    val seq = if (has(wrapped, "sequence-7-lf")) 7 else if (has(wrapped, "sequence-3-lf")) 3 else 0
    val text = c.open.foldl({ opened: false, closed: false, ambiguous: false, payload: [], page: [] }, (t, line) =>
      if (line == openText) { ...t, opened: true, ambiguous: t.ambiguous or t.opened }
      else if (line == closeText) { ...t, closed: true, ambiguous: t.ambiguous or not(t.opened) or t.closed }
      else if (t.closed) { ...t, page: t.page.append(line) }
      else if (t.opened) { ...t, payload: t.payload.append(line) }
      else t)
    val error = if (seq == 0) "missing <SEQUENCE>"
      else if (not(text.opened) or not(text.closed) or text.ambiguous) "ambiguous TEXT boundary"
      else if (fault != "allow-duplicate" and c.documents.indices().exists(i => c.documents[i].sequence == seq)) "duplicate sequence"
      else ""
    if (error != "") { ...c, error: error }
    else {
      val d = { sequence: seq, form: "EX-10",
        filename: if (has(wrapped, "filename-lf")) ["ex.txt"] else [],
        description: if (has(wrapped, "description-lf")) ["Second exhibit"] else [],
        wrapped: if (fault == "normalize-wrap") c.open.append("end-document-lf") else wrapped,
        payload: if (fault == "include-page") text.payload.concat(text.page) else text.payload }
      { error: "", open: [], documents:
        if (fault == "reverse-order") [d].concat(c.documents) else c.documents.append(d) }
    }
  }

  pure def collectLine(c: Collection, line: str, fault: str): Collection =
    if (c.error != "") c
    else if (Set(openDocument, "document-lf").contains(line) and c.open != []) { ...c, error: "ambiguous document boundary" }
    else if (line == closeDocument) block(c, fault)
    else { ...c, open: c.open.append(line) }

  pure def parse(id: str, fault: str): Result = {
    val single = Set("parse-count-short", "parse-no-end", "slice-signed-final", "slice-unsigned-final",
      "slice-signed-no-end", "slice-unsigned-end", "slice-trailing").contains(id)
    val count = if (id == "parse-count-long" or (single and id != "parse-count-short")) 1 else 2
    val lines = if (single) first else first.concat(if (id == "parse-duplicate") first else second(id))
    val c = lines.foldl({ error: "", open: [], documents: [] }, (acc, line) => collectLine(acc, line, fault))
    val signed = Set("slice-signed-final", "slice-signed-no-end").contains(id)
    val ending = if (id == "parse-no-end") [] else if (id == "slice-unsigned-final") ["sec-end-eof"]
      else ["sec-end-lf"]
    val trailer = if (id == "slice-trailing") ["junk-lf"]
      else if (Set("slice-signed-final", "slice-unsigned-end").contains(id)) ["pem-end-eof"] else []
    val error = if (c.error != "") c.error
      else if (c.open != []) "unterminated DOCUMENT"
      else if (ending == []) "expected DOCUMENT or end of submission"
      else if (trailer != (if (signed) ["pem-end-eof"] else []) and fault != "ignore-trailer") "unexpected submission trailer"
      else if (c.documents.length() != count and fault != "ignore-count") "document count mismatch"
      else ""
    if (error != "" and not(fault == "return-prefix" and c.documents != [])) output("Left", error)
    else {
      val query = if (id == "slice-gap") [4] else if (id == "slice-exact") [3]
        else if (sliceCases.contains(id)) [7] else []
      val selected = if (fault == "fill-gap" and query == [4]) [c.documents[0]]
        else c.documents.foldl([], (ds, d) => if (query == [d.sequence]) ds.append(d) else ds)
      { ...output("Parsed", ""), documents: c.documents, selected: selected }
    }
  }

  action begin(id: str): bool = all { input' = id, done' = false, result' = pending }
  action statusInit = begin("fetch-status")
  action partialInit = begin("fetch-partial")
  action sizeInit = begin("fetch-short")
  action documentInit = begin("fetch-document")
  action headerInit = begin("fetch-header")
  action accessionInit = begin("fetch-accession")
  action positiveInit = begin("fetch-count")
  action opaqueInit = begin("fetch-opaque")
  action countInit = begin("parse-count-long")
  action orderInit = begin("parse-order")
  action duplicateInit = begin("parse-duplicate")
  action laterInit = begin("parse-unclosed-text")
  action sliceInit = begin("slice-exact")
  action gapInit = begin("slice-gap")
  action trailerInit = begin("slice-signed-no-end")
  pure val witnesses = Set("fetch-status", "fetch-partial", "fetch-short", "fetch-document", "fetch-header",
    "fetch-accession", "fetch-count", "fetch-opaque", "parse-count-long", "parse-order", "parse-duplicate",
    "parse-unclosed-text", "slice-exact", "slice-gap", "slice-signed-no-end")
  action otherCasesInit = {
    nondet id = cases.exclude(witnesses).oneOf()
    begin(id)
  }
  action init = any { statusInit, partialInit, sizeInit, documentInit, headerInit, accessionInit,
    positiveInit, opaqueInit, countInit, orderInit, duplicateInit, laterInit, sliceInit, gapInit,
    trailerInit, otherCasesInit }

  action decide(fault: str): bool = all {
    input' = input, done' = true,
    result' = if (done) result else if (fetchCases.contains(input)) fetch(input, fault) else parse(input, fault),
  }
  action step = decide("")
  action wrongStatus = decide("body-first")
  action wrongPartial = decide("allow-partial")
  action wrongSize = decide("ignore-size")
  action wrongDocument = decide("skip-document")
  action wrongHeader = decide("skip-header")
  action wrongAccession = decide("skip-accession")
  action wrongPositive = decide("allow-zero")
  action wrongEnumeration = decide("require-enumeration")
  action wrongCount = decide("ignore-count")
  action wrongOrder = decide("reverse-order")
  action wrongDuplicate = decide("allow-duplicate")
  action wrongLater = decide("return-prefix")
  action wrongWrapped = decide("normalize-wrap")
  action wrongPayload = decide("include-page")
  action wrongGap = decide("fill-gap")
  action wrongTrailer = decide("ignore-trailer")

  // Expected byte slices are listed independently of collectLine and block.
  pure val expectedA = { sequence: 7, form: "EX-10", filename: [], description: [],
    wrapped: ["document-crlf", "ex-10-lf", "sequence-7-lf", "text-crlf", "opaque-ff-crlf",
      "nul-lf", "dash-lf", "indent-end-text-crlf", "blank-lf", "page-lf", "indent-end-document-crlf"],
    payload: ["opaque-ff-crlf", "nul-lf", "dash-lf"] }
  pure val expectedB = { sequence: 3, form: "EX-10", filename: ["ex.txt"], description: ["Second exhibit"],
    wrapped: ["document-crlf", "ex-10-lf", "sequence-3-lf", "filename-lf", "description-lf",
      "text-crlf", "opaque-ff-crlf", "nul-lf", "dash-lf", "indent-end-text-crlf", "blank-lf", "page-lf",
      "indent-end-document-crlf"], payload: ["opaque-ff-crlf", "nul-lf", "dash-lf"] }
  pure def expected(id: str): Result =
    if (id == "fetch-opaque") { ...output("Bytes", ""), body: ["0000021344-96-000006", "0000021344-96-000006",
      "0000021344-96-000006", "count-one", "opaque-00-ff", "space-fill"] }
    else if (id == "fetch-status") output("UnsuccessfulStatus", "404")
    else if (id == "fetch-document") output("InvalidPayload", "unexpected SEC-DOCUMENT accession")
    else if (id == "fetch-header") output("InvalidPayload", "missing SEC-HEADER")
    else if (id == "fetch-accession") output("InvalidPayload", "unexpected header accession")
    else if (id == "fetch-count") output("InvalidPayload", "decimal field out of range")
    else if (fetchCases.contains(id)) output("InvalidPayload", "incomplete submission response")
    else if (id == "slice-exact") { ...output("Parsed", ""), documents: [expectedA, expectedB], selected: [expectedB] }
    else if (Set("parse-order", "slice-gap").contains(id)) { ...output("Parsed", ""), documents: [expectedA, expectedB] }
    else if (Set("slice-signed-final", "slice-unsigned-final").contains(id))
      { ...output("Parsed", ""), documents: [expectedA], selected: [expectedA] }
    else if (Set("parse-count-short", "parse-count-long").contains(id)) output("Left", "document count mismatch")
    else if (id == "parse-duplicate") output("Left", "duplicate sequence")
    else if (id == "parse-later") output("Left", "missing <SEQUENCE>")
    else if (id == "parse-nested-document") output("Left", "ambiguous document boundary")
    else if (id == "parse-unclosed-document") output("Left", "unterminated DOCUMENT")
    else if (Set("parse-nested-text", "parse-unclosed-text").contains(id)) output("Left", "ambiguous TEXT boundary")
    else if (id == "parse-no-end") output("Left", "expected DOCUMENT or end of submission")
    else output("Left", "unexpected submission trailer")

  val operationContract = not(done) or result == expected(input)
  val unfinished = not(done)
}
