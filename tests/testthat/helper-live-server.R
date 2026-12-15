## Guard for the integration tests against https://test-server.brapi.org.
## They run whenever the server answers /serverinfo with a successful JSON
## response, on CI as well as locally, and skip otherwise with the HTTP
## status in the skip message. The server is pinged once per test run.

LIVE_SERVER <- "https://test-server.brapi.org"

live_server <- new.env(parent = emptyenv())

live_server_ping <- function() {
  if (is.null(live_server$ping)) {
    con <- brapi_connection(LIVE_SERVER, timeout = 30)
    live_server$ping <- suppressMessages(brapi_ping(con))
  }
  live_server$ping
}

skip_if_brapi_down <- function(ping = live_server_ping()) {
  # brapi_ping() also counts a 401/403 as reachable; the tests need data.
  if (isTRUE(ping) && identical(attr(ping, "status"), 200L)) {
    return(invisible(TRUE))
  }
  status <- attr(ping, "status")
  reason <- if (is.null(status) || is.na(status)) {
    "no response"
  } else {
    paste("HTTP", status)
  }
  testthat::skip(paste0(
    "BrAPI test server unavailable (", reason, " from /serverinfo)"
  ))
}

## The test server's demo data changes without notice (in December 2026 it
## lost every germplasm record). Skip when the server itself has no records
## at `endpoint`. This asks the server directly rather than through
## brapiR2, so a brapiR2 bug that returns an empty result still fails.
skip_if_server_empty <- function(endpoint) {
  resp <- httr2::request(LIVE_SERVER) |>
    httr2::req_url_path_append("brapi", "v2", endpoint) |>
    httr2::req_url_query(pageSize = 1) |>
    httr2::req_error(is_error = function(resp) FALSE) |>
    httr2::req_perform()
  total <- tryCatch(
    httr2::resp_body_json(resp)$metadata$pagination$totalCount,
    error = function(e) NULL
  )
  if (identical(as.integer(total), 0L)) {
    testthat::skip(paste0("No records at /", endpoint, " on the test server"))
  }
  invisible(TRUE)
}
