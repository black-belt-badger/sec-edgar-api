module Submissions {
  type Input = {
    requested: str, reported: str, accessionNumber: List[str], form: List[str],
    filingDate: List[str], primaryDocument: List[str],
  }
  type Url = { issuer: str, number: str, document: str }
  type Filing = { index: int, number: str, form: str, day: str, url: List[Url] }

  var payload: Input
  var phase: str
  // Private accumulator until acceptance. Rejection discards even a valid prefix.
  var rows: List[Filing]

  pure val issuers = Set("123", "829224")
  pure val first = "0000000123-24-000002"
  pure val second = "0000000123-24-000001"
  pure val badNumber = "invalid"
  pure val unsafe = "../elsewhere"
  pure val forms = Set("10-K", "10-K/A")
  pure val days = Set("2024-11-20", "2024-11-19")

  // All lengths 0..2, with independent choices at each occupied position.
  pure def column(xs: Set[str], ys: Set[str]): Set[List[str]] =
    Set([]).union(xs.map(x => [x])).union(xs.map(x => ys.map(y => [x, y])).flatten())

  action begin(p: Input): bool = all {
    payload' = p, phase' = "reading", rows' = [],
  }

  action bounded = {
    nondet request = issuers.oneOf()
    nondet response = issuers.oneOf()
    nondet ns = column(Set(first, badNumber), Set(second, badNumber)).oneOf()
    nondet fs = column(forms, forms).oneOf()
    nondet ds = column(days, days).oneOf()
    nondet ps = column(Set("amended.htm", "", unsafe), Set("annual.htm", "", unsafe)).oneOf()
    begin({ requested: request, reported: response, accessionNumber: ns,
      form: fs, filingDate: ds, primaryDocument: ps })
  }

  // Also check the exact, longer example and its short-column counterpart.
  pure val sameDay: Input = {
    requested: "123", reported: "123",
    accessionNumber: [first, second, "0000000123-24-000003"],
    form: ["10-K/A", "10-K", "8-K"],
    filingDate: ["2024-11-20", "2024-11-20", "2024-11-20"],
    primaryDocument: ["amended.htm", "annual.htm", ""],
  }
  action sameDayInit = begin(sameDay)
  action shortInit = begin(sameDay.with("primaryDocument", ["amended.htm", "annual.htm"]))
  action init = any { bounded, sameDayInit, shortInit }

  action reject = all { phase' = "rejected", rows' = [] }

  action readRow(i: int): bool = {
    val n = payload.accessionNumber[i]
    val doc = payload.primaryDocument[i]
    val url = if (doc == "") [] else [{ issuer: payload.requested, number: n, document: doc }]
    if (n == badNumber or doc == unsafe) reject
    else all {
      phase' = "reading",
      rows' = rows.append({ index: i, number: n, form: payload.form[i],
        day: payload.filingDate[i], url: url }),
    }
  }

  // Consume one cell from each column together, like parseSubmissions.
  action decode(truncate: bool): bool = {
    val i = rows.length()
    val ends = Set(payload.accessionNumber.length(), payload.form.length(),
      payload.filingDate.length(), payload.primaryDocument.length())
    all {
      payload' = payload,
      if (phase != "reading") all { phase' = phase, rows' = rows }
      else if (payload.requested != payload.reported) reject
      else if (ends.contains(i)) {
        // Fault: finish at the first exhausted column, even if others continue.
        if (truncate or ends == Set(i)) all { phase' = "accepted", rows' = rows }
        else reject
      }
      else readRow(i),
    }
  }
  action step = decode(false)
  action faultyStep = decode(true)

  // Specify the contract over whole input columns, independently of the cursor.
  val matching = payload.requested == payload.reported
  val numberCount = payload.accessionNumber.length()
  val aligned = and {
    payload.form.length() == numberCount, payload.filingDate.length() == numberCount,
    payload.primaryDocument.length() == numberCount,
  }
  val valid = and {
    payload.accessionNumber.indices().forall(i => payload.accessionNumber[i] != badNumber),
    payload.primaryDocument.indices().forall(i => payload.primaryDocument[i] != unsafe),
  }
  val issuerMatches = phase != "accepted" or matching
  val equalLengths = phase != "accepted" or aligned
  val validRows = phase != "accepted" or valid
  val allOrNothing = phase == "reading" or
    (if (matching and aligned and valid) phase == "accepted"
     else phase == "rejected" and rows == [])
  val sourceOrder = phase != "accepted" or and {
    rows.length() == numberCount,
    rows.indices().forall(i => and {
      rows[i].index == i, rows[i].number == payload.accessionNumber[i],
      rows[i].form == payload.form[i], rows[i].day == payload.filingDate[i],
    }),
  }
  val ownDocument = phase != "accepted" or rows.indices().forall(i => {
    val doc = payload.primaryDocument[i]
    val url = rows[i].url
    if (doc == "") url == []
    else and {
      url.length() == 1, url[0].issuer == payload.requested,
      url[0].number == payload.accessionNumber[i], url[0].document == doc,
    }
  })

  // Deliberately false on the accepted fixture, to require a concrete trace.
  val noSameDay = not(payload == sameDay and phase == "accepted")
}
