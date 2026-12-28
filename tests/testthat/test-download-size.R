start_size_limit_server <- function() {
  skip_if_not_installed("processx")
  server_file <- tempfile("size-server-", fileext = ".R")
  port_file <- tempfile("size-port-")
  writeLines(
    c(
      "args <- commandArgs(trailingOnly = TRUE)",
      "port_file <- args[[1]]",
      "bind_server <- function() {",
      "  for (p in 18120:18220) {",
      "    sock <- tryCatch(serverSocket(p), error = function(e) NULL)",
      "    if (!is.null(sock)) return(list(sock = sock, port = p))",
      "  }",
      "  stop('no free port')",
      "}",
      "bound <- bind_server()",
      "writeLines(as.character(bound$port), port_file)",
      "sock <- bound$sock",
      "on.exit(close(sock), add = TRUE)",
      "repeat {",
      "  con <- tryCatch(socketAccept(sock, blocking = TRUE, open = 'r+b'), error = function(e) NULL)",
      "  if (is.null(con)) next",
      "  req <- tryCatch(readLines(con, n = 1L), error = function(e) '')",
      "  path <- '/' ",
      "  if (length(req) && grepl('GET ', req[[1]], fixed = TRUE)) {",
      "    path <- sub('GET ([^ ]+) .*', '\\\\1', req[[1]])",
      "  }",
      "  if (identical(path, '/small')) {",
      "    body <- charToRaw('hello-world')",
      "    hdr <- paste0('HTTP/1.1 200 OK\\r\\nContent-Length: ', length(body), '\\r\\nConnection: close\\r\\n\\r\\n')",
      "    writeBin(charToRaw(hdr), con)",
      "    writeBin(body, con)",
      "  } else if (identical(path, '/huge-cl')) {",
      "    n <- 200000L",
      "    hdr <- paste0('HTTP/1.1 200 OK\\r\\nContent-Length: ', n, '\\r\\nConnection: close\\r\\n\\r\\n')",
      "    writeBin(charToRaw(hdr), con)",
      "    chunk <- as.raw(rep(65L, 1000L))",
      "    sent <- 0L",
      "    while (sent < n) {",
      "      writeBin(chunk, con)",
      "      sent <- sent + length(chunk)",
      "      Sys.sleep(0.01)",
      "    }",
      "  } else if (identical(path, '/huge-chunked')) {",
      "    hdr <- 'HTTP/1.1 200 OK\\r\\nTransfer-Encoding: chunked\\r\\nConnection: close\\r\\n\\r\\n'",
      "    writeBin(charToRaw(hdr), con)",
      "    payload <- as.raw(rep(66L, 1000L))",
      "    hex <- sprintf('%x', length(payload))",
      "    for (i in seq_len(200L)) {",
      "      writeBin(charToRaw(paste0(hex, '\\r\\n')), con)",
      "      writeBin(payload, con)",
      "      writeBin(charToRaw('\\r\\n'), con)",
      "      Sys.sleep(0.01)",
      "    }",
      "    writeBin(charToRaw('0\\r\\n\\r\\n'), con)",
      "  } else {",
      "    writeBin(charToRaw('HTTP/1.1 404 Not Found\\r\\nContent-Length: 0\\r\\nConnection: close\\r\\n\\r\\n'), con)",
      "  }",
      "  try(close(con), silent = TRUE)",
      "}"
    ),
    server_file
  )
  proc <- processx::process$new(
    file.path(R.home("bin"), if (.Platform$OS.type == "windows") "Rscript.exe" else "Rscript"),
    c("--vanilla", server_file, port_file),
    stdout = tempfile("size-server-log-"),
    stderr = tempfile("size-server-err-")
  )
  deadline <- Sys.time() + 10
  while (!file.exists(port_file) && proc$is_alive() && Sys.time() < deadline) {
    Sys.sleep(0.05)
  }
  if (!file.exists(port_file) || !proc$is_alive()) {
    if (proc$is_alive()) proc$kill()
    unlink(c(server_file, port_file))
    skip("local size-limit server did not start")
  }
  port <- as.integer(readLines(port_file, warn = FALSE)[[1]])
  list(proc = proc, port = port, files = c(server_file, port_file))
}

stop_size_limit_server <- function(server) {
  if (!is.null(server$proc) && server$proc$is_alive()) {
    server$proc$kill()
  }
  unlink(server$files)
}

test_that("bounded GET keeps a small local response", {
  server <- start_size_limit_server()
  on.exit(stop_size_limit_server(server), add = TRUE)
  dest <- tempfile(fileext = ".bin")
  on.exit(unlink(dest), add = TRUE)
  resp <- replicateEverything:::http_get_bounded(
    paste0("http://127.0.0.1:", server$port, "/small"),
    dest = dest,
    timeout = 10,
    max_bytes = 4096
  )
  expect_equal(httr::status_code(resp), 200L)
  expect_true(file.exists(dest))
  expect_equal(readBin(dest, what = "raw", n = 32), charToRaw("hello-world"))
})

test_that("oversized Content-Length is aborted during transfer", {
  server <- start_size_limit_server()
  on.exit(stop_size_limit_server(server), add = TRUE)
  dest <- tempfile(fileext = ".bin")
  on.exit(unlink(dest), add = TRUE)
  t0 <- proc.time()[["elapsed"]]
  expect_error(
    replicateEverything:::http_get_bounded(
      paste0("http://127.0.0.1:", server$port, "/huge-cl"),
      dest = dest,
      timeout = 15,
      max_bytes = 4096
    ),
    "size limit"
  )
  elapsed <- proc.time()[["elapsed"]] - t0
  expect_lt(elapsed, 3)
  if (file.exists(dest)) {
    expect_lte(file.info(dest)$size, 4096)
  }
})

test_that("chunked streaming bodies are aborted during transfer", {
  server <- start_size_limit_server()
  on.exit(stop_size_limit_server(server), add = TRUE)
  dest <- tempfile(fileext = ".bin")
  on.exit(unlink(dest), add = TRUE)
  t0 <- proc.time()[["elapsed"]]
  expect_error(
    replicateEverything:::http_get_bounded(
      paste0("http://127.0.0.1:", server$port, "/huge-chunked"),
      dest = dest,
      timeout = 15,
      max_bytes = 4096
    ),
    "size limit"
  )
  elapsed <- proc.time()[["elapsed"]] - t0
  expect_lt(elapsed, 3)
  if (file.exists(dest)) {
    expect_lte(file.info(dest)$size, 4096)
  }
})

test_that("in-memory streaming responses are aborted during transfer", {
  server <- start_size_limit_server()
  on.exit(stop_size_limit_server(server), add = TRUE)
  t0 <- proc.time()[["elapsed"]]
  expect_error(
    replicateEverything:::http_get_bounded(
      paste0("http://127.0.0.1:", server$port, "/huge-chunked"),
      dest = NULL,
      timeout = 15,
      max_bytes = 4096
    ),
    "size limit"
  )
  elapsed <- proc.time()[["elapsed"]] - t0
  expect_lt(elapsed, 3)
})
