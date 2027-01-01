module SubmissionsHistory {
  type Case = { id: str, operation: str }
  type Columns = { numbers: List[str], forms: List[str], dates: List[str], documents: List[str] }
  type Row = { number: str, form: str, day: str, document: str, issuer: str }
  type Descriptor = { name: str, issuer: str, digits: List[int] }
  type Advertisement = { name: str, issuer: str }
  type Result = { kind: str, filename: str, rows: List[Row], names: List[str] }

  var input: Case
  var done: bool
  var result: Result

  pure val rootName = "CIK0000000123.json"
  pure val first = { name: "CIK0000000123-submissions-001.json", issuer: "123", digits: [48, 48, 49] }
  pure val second = { name: "CIK0000000123-submissions-002.json", issuer: "123", digits: [48, 48, 50] }
  pure val olderName = "CIK0000829224-submissions-002.json"
  pure val advertised = [
    { name: "CIK0000829224-submissions-001.json", issuer: "829224" },
    { name: olderName, issuer: "829224" },
  ]

  pure val rootCases = Set("files-empty", "files-missing", "files-null", "files-object",
    "bad-later", "foreign-name", "short-name", "unicode-name", "duplicates",
    "wrong-root", "wrong-empty-root", "empty-recent", "short-recent")
  pure val historyCases = Set("echo-absent", "echo-match", "echo-wrong", "echo-null",
    "short-history", "nested-history")
  pure val cases = rootCases.map(id => { id: id, operation: "recent" })
    .union(rootCases.map(id => { id: id, operation: "index" }))
    .union(Set({ id: "metadata", operation: "index" }))
    .union(historyCases.map(id => { id: id, operation: "historical" }))

  pure def answer(kind: str, file: str, rows: List[Row], names: List[str]): Result =
    { kind: kind, filename: file, rows: rows, names: names }

  action begin(c: Case): bool = all {
    input' = c, done' = false, result' = answer("Pending", "", [], []),
  }
  pure val namedCases = Set(
    { id: "files-missing", operation: "recent" },
    { id: "wrong-empty-root", operation: "index" },
    { id: "short-recent", operation: "recent" },
    { id: "files-null", operation: "index" },
    { id: "bad-later", operation: "index" },
    { id: "foreign-name", operation: "index" },
    { id: "duplicates", operation: "index" },
    { id: "metadata", operation: "index" },
    { id: "echo-match", operation: "historical" },
    { id: "echo-absent", operation: "historical" },
    { id: "echo-null", operation: "historical" },
    { id: "short-history", operation: "historical" }
  )
  action boundedInit = {
    nondet c = cases.exclude(namedCases).oneOf()
    begin(c)
  }
  action witness(id: str, op: str): bool = {
    val c = { id: id, operation: op }
    all { cases.contains(c), begin(c) }
  }
  action recentInit = witness("files-missing", "recent")
  action identityInit = witness("wrong-empty-root", "index")
  action recentShapeInit = witness("short-recent", "recent")
  action arrayInit = witness("files-null", "index")
  action laterInit = witness("bad-later", "index")
  action nameInit = witness("foreign-name", "index")
  action orderInit = witness("duplicates", "index")
  action metadataInit = witness("metadata", "index")
  action targetInit = witness("echo-match", "historical")
  action optionalInit = witness("echo-absent", "historical")
  action echoInit = witness("echo-null", "historical")
  action historyShapeInit = witness("short-history", "historical")
  action init = any {
    boundedInit, recentInit, identityInit, recentShapeInit, arrayInit, laterInit, nameInit, orderInit, metadataInit, targetInit, optionalInit, echoInit, historyShapeInit
  }

  // Reuse the complete same-day rows and the short-document-column pattern
  // from Submissions. Here columns are already typed and values are valid.
  pure val recentColumns = {
    numbers: ["0000000123-24-000002", "0000000123-24-000001", "0000000123-24-000003"],
    forms: ["10-K/A", "10-K", "8-K"], dates: ["2024-11-20", "2024-11-20", "2024-11-20"],
    documents: ["amended.htm", "annual.htm", ""],
  }
  pure val historyColumns = {
    numbers: ["0000000123-20-000002", "0000829224-20-000001"],
    forms: ["10-K/A", "10-K"], dates: ["2020-11-20", "2020-11-20"],
    documents: ["amended.htm", ""],
  }
  pure val emptyColumns = { numbers: [], forms: [], dates: [], documents: [] }
  pure def aligned(c: Columns): bool =
    Set(c.numbers.length(), c.forms.length(), c.dates.length(), c.documents.length()).size() == 1

  // Every bounded column mismatch is a short document column.
  pure def project(c: Columns, issuer: str): List[Row] = c.documents.foldl([], (rows, document) => {
    val i = rows.length()
    rows.append({ number: c.numbers[i], form: c.forms[i], day: c.dates[i],
      document: document, issuer: if (document == "") "" else issuer })
  })

  pure def descriptors(id: str): List[Descriptor] =
    if (Set("duplicates", "metadata").contains(id)) [second, first, second]
    else if (id == "bad-later") [first, { name: "", issuer: "", digits: [] }]
    else if (id == "foreign-name") [first, { ...second, name: olderName, issuer: "829224" }]
    else if (id == "short-name") [first, { ...second, name: "CIK0000000123-submissions-02.json", digits: [48, 50] }]
    else if (id == "unicode-name") [first, { ...second, name: "CIK0000000123-submissions-００２.json", digits: [65296, 65296, 65298] }]
    else []

  pure def validName(d: Descriptor, checkIssuer: bool): bool = and {
    d.name != "", not(checkIssuer) or d.issuer == "123", d.digits.length() == 3,
    d.digits.indices().forall(i => d.digits[i] >= 48 and d.digits[i] <= 57),
  }

  pure def root(c: Case, fault: str): Result = {
    val reported = if (Set("wrong-root", "wrong-empty-root").contains(c.id)) "829224" else "123"
    val columns = if (Set("wrong-empty-root", "empty-recent").contains(c.id)) emptyColumns
      else if (c.id == "short-recent") recentColumns.with("documents", ["amended.htm", "annual.htm"])
      else recentColumns
    val isArray = not(Set("files-missing", "files-null", "files-object").contains(c.id))
    val entries = descriptors(c.id)
    // A changed count and date range cannot remove valid descriptors.
    val metadata = if (c.id == "metadata") { count: 0, fromYear: 1990, toYear: 1990 }
      else { count: 2, fromYear: 2020, toYear: 2020 }
    val rows = project(columns, "123")
    val reject = answer("InvalidPayload", rootName, [], [])
    if (reported != "123" and not(fault == "identity" and columns.numbers == [])) reject
    else if (not(aligned(columns)) and fault != "recent-shape") reject
    else if (c.operation == "recent" and fault != "recent") answer("Success", rootName, rows, [])
    else if (not(isArray) and fault != "array") reject
    else {
      val names = entries.foldl([], (names, d) =>
        if (validName(d, fault != "name")) names.append(d.name) else names)
      if (names.length() != entries.length() and fault != "later") reject
      else {
        val selected = if (fault == "metadata" and metadata.count == 0) []
          else if (fault == "order") names.foldl([], (seen, name) =>
          if (seen.indices().exists(i => seen[i] == name)) seen else seen.append(name)) else names
        answer("Success", rootName, rows, selected)
      }
    }
  }

  pure def history(id: str, file: Advertisement, fault: str): Result = {
    val filename = if (fault == "target") advertised[0].name else file.name
    val echo = if (id == "echo-match") "829224"
      else if (id == "echo-wrong") "123" else if (id == "echo-null") "null" else "absent"
    val columns = if (id == "short-history") historyColumns.with("documents", ["amended.htm"])
      else historyColumns
    // The first historical accession starts with 123, a different issuer.
    val issuer = if (fault == "url") "123" else file.issuer
    val compatible = echo == file.issuer or (echo == "absent" and fault != "optional") or fault == "echo"
    if (compatible and id != "nested-history" and (aligned(columns) or fault == "history-shape"))
      answer("Success", filename, project(columns, issuer), [])
    else answer("InvalidPayload", filename, [], [])
  }

  action decide(fault: str): bool = all {
    input' = input,
    done' = true,
    result' = if (done) result else if (input.operation == "historical") history(input.id, advertised[1], fault)
      else root(input, fault),
  }
  action step = decide("")
  action wrongRecent = decide("recent")
  action wrongIdentity = decide("identity")
  action wrongRecentShape = decide("recent-shape")
  action wrongArray = decide("array")
  action wrongLater = decide("later")
  action wrongName = decide("name")
  action wrongOrder = decide("order")
  action wrongMetadata = decide("metadata")
  action wrongTarget = decide("target")
  action wrongOptional = decide("optional")
  action wrongEcho = decide("echo")
  action wrongHistoryShape = decide("history-shape")
  action wrongUrl = decide("url")

  // An outcome table over fixture cases, independent of the decoder's tests
  // and column projection. Rejection has neither rows nor advertised names.
  pure val expectedRecent = [
    { number: "0000000123-24-000002", form: "10-K/A", day: "2024-11-20", document: "amended.htm", issuer: "123" },
    { number: "0000000123-24-000001", form: "10-K", day: "2024-11-20", document: "annual.htm", issuer: "123" },
    { number: "0000000123-24-000003", form: "8-K", day: "2024-11-20", document: "", issuer: "" },
  ]
  pure val expectedHistory = [
    { number: "0000000123-20-000002", form: "10-K/A", day: "2020-11-20", document: "amended.htm", issuer: "829224" },
    { number: "0000829224-20-000001", form: "10-K", day: "2020-11-20", document: "", issuer: "" },
  ]
  pure def expected(c: Case): Result =
    if (c.operation == "historical") {
      if (Set("echo-match", "echo-absent").contains(c.id))
        answer("Success", "CIK0000829224-submissions-002.json", expectedHistory, [])
      else answer("InvalidPayload", "CIK0000829224-submissions-002.json", [], [])
    } else {
      val file = "CIK0000000123.json"
      val names = ["CIK0000000123-submissions-002.json", "CIK0000000123-submissions-001.json",
        "CIK0000000123-submissions-002.json"]
      if (c.id == "empty-recent") answer("Success", file, [], [])
      else if (c.operation == "index" and Set("duplicates", "metadata").contains(c.id)) answer("Success", file, expectedRecent, names)
      else if (c.id == "files-empty" or (c.operation == "recent" and
        not(Set("short-recent", "wrong-root", "wrong-empty-root").contains(c.id))))
        answer("Success", file, expectedRecent, [])
      else answer("InvalidPayload", file, [], [])
    }
  val operationContract = not(done) or result == expected(input)
  val unfinished = not(done)
}
