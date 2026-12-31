module RequestResponse {
  // Concrete targets from the reviewed cases. Each operation has one route
  // except Concept and Frame, which also exercise an API-owned spelling.
  pure val routes = Map(
    "ticker" -> "/files/company_tickers.json",
    "submissions" -> "/submissions/CIK0000829224.json",
    "history-index" -> "/submissions/CIK0000829224.json",
    "history-file" -> "/submissions/CIK0000829224-submissions-002.json",
    "facts" -> "/api/xbrl/companyfacts/CIK0000829224.json",
    "concept" -> "/api/xbrl/companyconcept/CIK0000829224/us-gaap/Assets.json",
    "concept-escaped" -> "/api/xbrl/companyconcept/CIK0000829224/custom%2Fname/Tag%3F%23.json",
    "frame" -> "/api/xbrl/frames/us-gaap/Assets/USD/CY2024Q3I.json",
    "frame-compound" -> "/api/xbrl/frames/us-gaap/EarningsPerShareBasic/USD-per-shares/CY2024Q3.json",
    "primary-index" -> "/Archives/edgar/data/21344/000002134400000024/0000021344-00-000024-index.htm",
    "complete-index" -> "/Archives/edgar/data/21344/000002134496000006/0000021344-96-000006-index.htm",
    "complete-text" -> "/Archives/edgar/data/21344/0000021344-96-000006.txt"
  )
  pure val wwwCases = Set("ticker", "primary-index", "complete-index", "complete-text")

  // The decoder classes are inputs. Only the JSON operation family has a
  // syntax-error class. Schema and issuer errors remain distinct inputs.
  pure val bodies = Map(
    "json" -> Set("valid", "malformed", "schema", "issuer"),
    "primary" -> Set("valid", "schema"),
    "complete-index" -> Set("valid", "schema"),
    "complete-text" -> Set("valid", "schema")
  )
  pure val codes = Set(199, 200, 206, 299, 300, 429)
  pure val requests = routes.keys().map(id => { operation: id, code: 0, body: "request" })
  pure val responses = bodies.keys().fold(Set(), (cases, op) =>
    cases.union(codes.fold(Set(), (atCodes, code) =>
      atCodes.union(bodies.get(op).map(body => { operation: op, code: code, body: body })))))

  type Input = { operation: str, code: int, body: str }
  type Target = { method: str, tls: bool, port: int, host: str, path: str, query: str, userAgent: bool }
  var input: Input
  var done: bool
  var target: Target
  var result: str

  action init = {
    nondet pick = requests.union(responses).oneOf()
    all {
      input' = pick,
      done' = false,
      target' = { method: "", tls: false, port: 0, host: "", path: "", query: "", userAgent: false },
      result' = "pending",
    }
  }

  pure def prepare(op: str): Target = {
    method: "GET", tls: true, port: 443,
    host: if (wwwCases.contains(op)) "www.sec.gov" else "data.sec.gov",
    path: routes.get(op), query: "", userAgent: false,
  }

  pure def classify(response: Input): str =
    if (response.code < 200 or response.code > 299) "UnsuccessfulStatus"
    else if (Set("complete-index", "complete-text").contains(response.operation) and response.code != 200)
      "InvalidPayload"
    else if (response.body == "valid") "Success"
    else if (response.body == "malformed") "InvalidJson"
    else "InvalidPayload"

  action finish(request: Target, response: str): bool = all {
    input' = input,
    done' = true,
    target' = request,
    result' = response,
  }

  action nextTarget(request: Target): bool =
    if (done) finish(target, result) else finish(request, result)

  action nextResponse(response: str): bool =
    if (done) finish(target, result) else finish(target, response)

  action step =
    if (input.body == "request") nextTarget(prepare(input.operation))
    else nextResponse(classify(input))

  val requestPrepared = (done and input.body == "request").implies(all {
    target.method == "GET", target.tls, target.port == 443,
    Set("www.sec.gov", "data.sec.gov").contains(target.host),
    (target.host == "www.sec.gov") == wwwCases.contains(input.operation),
    target.path == routes.get(input.operation),
    target.query == "", not(target.userAgent),
  })
  val successfulStatus = Set(200, 206, 299).contains(input.code)
  val statusFirst = (done and input.body != "request").implies(
    (result == "UnsuccessfulStatus") == not(successfulStatus))
  val jsonClassification = (done and input.operation == "json" and successfulStatus).implies(all {
    (result == "Success") == (input.body == "valid"),
    (result == "InvalidJson") == (input.body == "malformed"),
    (result == "InvalidPayload") == Set("schema", "issuer").contains(input.body),
  })
  val primaryClassification = (done and input.operation == "primary" and successfulStatus).implies(
    result == (if (input.body == "valid") "Success" else "InvalidPayload"))
  val completeClassification = (done and successfulStatus and
    Set("complete-index", "complete-text").contains(input.operation)).implies(
    result == (if (input.code == 200 and input.body == "valid") "Success" else "InvalidPayload"))

  // Each fault acts only at its independently checked, reachable trigger.
  val routeTrigger = input.body == "request" and input.operation == "concept-escaped"
  val precedenceTrigger = input == { operation: "json", code: 429, body: "malformed" }
  val upperBoundTrigger = input == { operation: "json", code: 299, body: "valid" }
  val jsonTrigger = input == { operation: "json", code: 200, body: "malformed" }
  val primaryTrigger = input == { operation: "primary", code: 206, body: "valid" }
  val completeIndexTrigger = input == { operation: "complete-index", code: 206, body: "valid" }
  val completeTextTrigger = input == { operation: "complete-text", code: 206, body: "valid" }

  val noRouteTrigger = not(done and routeTrigger)
  val noPrecedenceTrigger = not(done and precedenceTrigger)
  val noUpperBoundTrigger = not(done and upperBoundTrigger)
  val noJsonTrigger = not(done and jsonTrigger)
  val noPrimaryTrigger = not(done and primaryTrigger)
  val noCompleteIndexTrigger = not(done and completeIndexTrigger)
  val noCompleteTextTrigger = not(done and completeTextTrigger)

  action wrongRoute =
    if (routeTrigger) nextTarget({ ...prepare(input.operation), host: "www.sec.gov" }) else step
  action wrongPrecedence = if (precedenceTrigger) nextResponse("InvalidJson") else step
  action wrongUpperBound = if (upperBoundTrigger) nextResponse("UnsuccessfulStatus") else step
  action wrongJson = if (jsonTrigger) nextResponse("InvalidPayload") else step
  action wrongPrimary = if (primaryTrigger) nextResponse("InvalidPayload") else step
  action wrongCompleteIndex = if (completeIndexTrigger) nextResponse("Success") else step
  action wrongCompleteText = if (completeTextTrigger) nextResponse("Success") else step
}
