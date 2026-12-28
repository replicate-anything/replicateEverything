#' HTTPS download policy for registry and study fetches
#'
#' One downloader for remote content: HTTPS only, allowlisted hosts, bounded
#' size and time, and no redirect onto private, loopback, link-local, or
#' metadata addresses.
#'
#' @name safe_download
#' @keywords internal
NULL

#' Default hosts the package may fetch
#' @keywords internal
default_download_allow_hosts <- function() {
  c(
    "github.com",
    "api.github.com",
    "raw.githubusercontent.com",
    "codeload.github.com",
    "objects.githubusercontent.com",
    "gist.githubusercontent.com",
    "media.githubusercontent.com",
    "dataverse.harvard.edu",
    "openicpsr.org",
    "www.openicpsr.org",
    "icpsr.umich.edu",
    "www.icpsr.umich.edu",
    "doi.icpsr.umich.edu"
  )
}

#' Hosts allowed for outbound fetches
#'
#' Includes GitHub, Harvard Dataverse, ICPSR, and
#' \code{options(replicateEverything.download_allow_hosts)}.
#'
#' Study YAML cannot widen this list. A declared \code{dataverse.server} is
#' used only to build the request URL; the host must already be on the
#' default allowlist or the administrator option. \code{extra_hosts} is
#' retained for call compatibility and is ignored.
#'
#' @param extra_hosts Ignored. Kept so existing callers do not break.
#' @return Character vector of lowercase hostnames.
#' @keywords internal
download_allow_hosts <- function(extra_hosts = NULL) {
  extra <- as.character(unlist(
    getOption("replicateEverything.download_allow_hosts", NULL),
    use.names = FALSE
  ))
  hosts <- c(default_download_allow_hosts(), extra)
  hosts <- unique(tolower(trimws(hosts)))
  hosts[nzchar(hosts)]
}

#' Whether a hostname is already on the download allowlist
#' @keywords internal
download_host_allowed <- function(host) {
  host <- tolower(trimws(as.character(host[[1]] %|na|% "")))
  if (!nzchar(host) || isTRUE(host_is_private_or_metadata(host))) {
    return(FALSE)
  }
  allow <- download_allow_hosts()
  if (host %in% allow) {
    return(TRUE)
  }
  any(vapply(allow, function(h) {
    endsWith(host, paste0(".", h))
  }, logical(1)))
}

#' Require a declared Dataverse / download host to be allowlisted
#'
#' YAML \code{dataverse.server} does not approve a new host. Administrators
#' add hosts with \code{options(replicateEverything.download_allow_hosts)}.
#'
#' @param server Hostname from yaml or a caller default.
#' @return Invisibly, the normalized hostname.
#' @keywords internal
assert_declared_download_server <- function(server) {
  host <- tolower(trimws(as.character(server[[1]] %|na|% "")))
  host <- sub("^https://", "", host)
  host <- sub("/.*$", "", host)
  if (!nzchar(host) || !isTRUE(download_host_allowed(host))) {
    stop(
      "Download host is not allowlisted: ", host, ". ",
      "YAML dataverse.server cannot widen the allowlist. ",
      "Administrators may add hosts with ",
      "options(replicateEverything.download_allow_hosts = ...).",
      call. = FALSE
    )
  }
  invisible(host)
}

#' Parse a URL into scheme, host, and path
#' @keywords internal
parse_download_url <- function(url) {
  url <- as.character(url[[1]] %|na|% "")
  m <- regexec(
    "^(https?)://(\\[[^]]+\\]|[^/:]+)(?::([0-9]+))?(/.*)?$",
    url,
    ignore.case = TRUE,
    perl = TRUE
  )
  hit <- regmatches(url, m)[[1]]
  if (length(hit) < 3L) {
    return(NULL)
  }
  host <- hit[[3]]
  host <- gsub("^\\[|\\]$", "", host)
  list(
    scheme = tolower(hit[[2]]),
    host = tolower(host),
    port = hit[[4]] %|na|% "",
    path = hit[[5]] %|na|% ""
  )
}

#' Whether a hostname or literal IP is private / metadata
#' @keywords internal
host_is_private_or_metadata <- function(host) {
  host <- tolower(trimws(as.character(host[[1]] %|na|% "")))
  if (!nzchar(host)) {
    return(TRUE)
  }
  if (host %in% c("localhost", "metadata", "metadata.google.internal")) {
    return(TRUE)
  }
  if (grepl("\\.local$", host) || grepl("\\.internal$", host)) {
    return(TRUE)
  }
  if (grepl("^[0-9.]+$", host)) {
    parts <- suppressWarnings(as.integer(strsplit(host, ".", fixed = TRUE)[[1]]))
    if (length(parts) != 4L || anyNA(parts) || any(parts < 0L | parts > 255L)) {
      return(TRUE)
    }
    if (parts[[1]] == 10L) return(TRUE)
    if (parts[[1]] == 127L) return(TRUE)
    if (parts[[1]] == 0L) return(TRUE)
    if (parts[[1]] == 169L && parts[[2]] == 254L) return(TRUE)
    if (parts[[1]] == 192L && parts[[2]] == 168L) return(TRUE)
    if (parts[[1]] == 172L && parts[[2]] >= 16L && parts[[2]] <= 31L) return(TRUE)
    if (parts[[1]] == 100L && parts[[2]] >= 64L && parts[[2]] <= 127L) return(TRUE)
    return(FALSE)
  }
  if (grepl(":", host, fixed = TRUE)) {
    if (host %in% c("::1", "::")) return(TRUE)
    if (grepl("^f[cd]", host) || grepl("^fe[89ab]", host)) return(TRUE)
    if (grepl("^::ffff:", host)) {
      mapped <- sub("^::ffff:", "", host)
      return(host_is_private_or_metadata(mapped))
    }
  }
  FALSE
}

#' Reject a URL that is not safe to fetch
#'
#' @param url Candidate URL.
#' @param extra_hosts Ignored. YAML cannot widen the allowlist.
#' @return Invisibly \code{url}, or stops.
#' @keywords internal
assert_download_url_allowed <- function(url, extra_hosts = NULL) {
  parsed <- parse_download_url(url)
  if (is.null(parsed)) {
    stop("Download URL is not a valid HTTPS URL: ", url, call. = FALSE)
  }
  if (!identical(parsed$scheme, "https")) {
    stop("Only HTTPS downloads are allowed: ", url, call. = FALSE)
  }
  if (isTRUE(host_is_private_or_metadata(parsed$host))) {
    stop("Refusing download from a private or metadata address: ", url, call. = FALSE)
  }
  if (!isTRUE(download_host_allowed(parsed$host))) {
    stop(
      "Download host is not allowlisted: ", parsed$host, ". ",
      "Allowed hosts are GitHub, Harvard Dataverse, ICPSR, and ",
      "options(replicateEverything.download_allow_hosts). ",
      "Study YAML cannot approve additional hosts.",
      call. = FALSE
    )
  }
  invisible(url)
}

#' Whether an HTTP error message is a download-size abort
#' @keywords internal
download_error_is_size_limit <- function(msg) {
  grepl(
    "file size|maxfilesize|maximum file size|too large|exceeded.*size|size limit",
    as.character(msg[[1]] %|na|% ""),
    ignore.case = TRUE
  )
}

#' Content-Length header as bytes, or NA
#' @keywords internal
response_content_length <- function(resp) {
  hdrs <- tryCatch(httr::headers(resp), error = function(e) NULL)
  if (is.null(hdrs)) {
    return(NA_real_)
  }
  raw <- hdrs[["content-length"]] %|na|% hdrs[["Content-Length"]] %|na|% NA
  val <- suppressWarnings(as.numeric(raw[[1]]))
  if (length(val) != 1L || is.na(val) || val < 0) {
    return(NA_real_)
  }
  val
}

#' Maximum download size in bytes
#' @keywords internal
download_max_bytes <- function() {
  val <- suppressWarnings(
    as.numeric(getOption("replicateEverything.download_max_bytes", 512 * 1024^2))[1]
  )
  if (length(val) != 1L || is.na(val) || val <= 0) {
    return(512 * 1024^2)
  }
  val
}

#' Optional GitHub token for API fetches
#' @keywords internal
github_download_token <- function() {
  for (nm in c("GITHUB_PAT", "GITHUB_TOKEN", "GH_TOKEN")) {
    val <- Sys.getenv(nm, unset = "")
    if (nzchar(val)) {
      return(val)
    }
  }
  ""
}

#' Request headers for an allowlisted download
#' @keywords internal
download_request_headers <- function(url, accept = NULL) {
  headers <- list(`User-Agent` = "replicateEverything")
  if (!is.null(accept) && nzchar(as.character(accept[[1]]))) {
    headers$Accept <- as.character(accept[[1]])
  }
  parsed <- parse_download_url(url)
  token <- github_download_token()
  if (!is.null(parsed) && nzchar(token) &&
      parsed$host %in% c("api.github.com", "github.com")) {
    headers$Authorization <- paste("Bearer", token)
  }
  headers
}

#' GET a URL with curl size limits enforced during transfer
#'
#' Used by the HTTPS allowlisted downloader and by local tests. \code{maxfilesize}
#' aborts oversized Content-Length and streaming bodies before the full payload
#' is written.
#'
#' @keywords internal
http_get_bounded <- function(
  url,
  dest = NULL,
  timeout = 20,
  max_bytes = download_max_bytes(),
  headers = list(`User-Agent` = "replicateEverything")
) {
  timeout <- as.numeric(timeout[[1]] %|na|% 20)
  if (!is.finite(timeout) || timeout <= 0) {
    timeout <- 20
  }
  max_bytes <- as.numeric(max_bytes[[1]] %|na|% download_max_bytes())
  args <- list(
    url = url,
    httr::timeout(timeout),
    httr::config(
      followlocation = 0L,
      maxfilesize = max_bytes,
      maxfilesize_large = max_bytes
    ),
    do.call(httr::add_headers, headers)
  )
  if (!is.null(dest)) {
    args <- c(args, list(httr::write_disk(dest, overwrite = TRUE)))
  }
  resp <- tryCatch(
    do.call(httr::GET, args),
    error = function(e) {
      if (!is.null(dest)) {
        unlink(dest)
      }
      msg <- conditionMessage(e)
      if (isTRUE(download_error_is_size_limit(msg))) {
        stop("Download exceeded size limit: ", url, call. = FALSE)
      }
      stop(e)
    }
  )
  cl <- response_content_length(resp)
  if (!is.na(cl) && cl > max_bytes) {
    if (!is.null(dest)) {
      unlink(dest)
    }
    stop("Download exceeded size limit: ", url, call. = FALSE)
  }
  if (!is.null(dest) && file.exists(dest)) {
    sz <- file.info(dest)$size
    if (isTRUE(sz > max_bytes)) {
      unlink(dest)
      stop("Download exceeded size limit: ", url, call. = FALSE)
    }
  } else if (is.null(dest) && httr::status_code(resp) < 300L) {
    raw <- httr::content(resp, as = "raw")
    if (length(raw) > max_bytes) {
      stop("Download exceeded size limit: ", url, call. = FALSE)
    }
  }
  resp
}

#' Follow HTTPS redirects while re-checking the allowlist
#' @keywords internal
safe_http_get <- function(
  url,
  dest = NULL,
  timeout = 20,
  extra_hosts = NULL,
  max_redirects = 5L,
  accept = NULL
) {
  current <- as.character(url[[1]])
  assert_download_url_allowed(current, extra_hosts = extra_hosts)
  timeout <- as.numeric(timeout[[1]] %|na|% 20)
  if (!is.finite(timeout) || timeout <= 0) {
    timeout <- 20
  }
  headers <- download_request_headers(current, accept = accept)
  max_bytes <- download_max_bytes()
  for (i in seq_len(as.integer(max_redirects) + 1L)) {
    headers <- download_request_headers(current, accept = accept)
    resp <- tryCatch(
      http_get_bounded(
        current,
        dest = dest,
        timeout = timeout,
        max_bytes = max_bytes,
        headers = headers
      ),
      error = function(e) {
        if (!is.null(dest)) {
          unlink(dest)
        }
        msg <- conditionMessage(e)
        if (isTRUE(download_error_is_size_limit(msg))) {
          stop("Download exceeded size limit: ", current, call. = FALSE)
        }
        stop(e)
      }
    )
    code <- httr::status_code(resp)
    cl <- response_content_length(resp)
    if (!is.na(cl) && cl > max_bytes) {
      if (!is.null(dest)) {
        unlink(dest)
      }
      stop("Download exceeded size limit: ", current, call. = FALSE)
    }
    if (code >= 300L && code < 400L) {
      loc <- httr::headers(resp)[["location"]]
      if (is.null(loc) || !nzchar(loc)) {
        stop("Redirect without Location from ", current, call. = FALSE)
      }
      next_url <- loc
      if (!grepl("^https://", next_url, ignore.case = TRUE)) {
        next_url <- httr::parse_url(current)
        # Resolve relative redirects against the current HTTPS URL.
        next_url <- xml_or_relative_redirect(current, loc)
      }
      assert_download_url_allowed(next_url, extra_hosts = extra_hosts)
      current <- next_url
      next
    }
    if (!is.null(dest) && file.exists(dest)) {
      sz <- file.info(dest)$size
      if (isTRUE(sz > max_bytes)) {
        unlink(dest)
        stop("Download exceeded size limit: ", url, call. = FALSE)
      }
    } else if (is.null(dest)) {
      raw <- httr::content(resp, as = "raw")
      if (length(raw) > max_bytes) {
        stop("Download exceeded size limit: ", url, call. = FALSE)
      }
    }
    return(resp)
  }
  stop("Too many redirects fetching ", url, call. = FALSE)
}

#' Resolve a possibly relative redirect Location
#' @keywords internal
xml_or_relative_redirect <- function(current, location) {
  location <- as.character(location[[1]])
  if (grepl("^https://", location, ignore.case = TRUE)) {
    return(location)
  }
  if (grepl("^http://", location, ignore.case = TRUE)) {
    stop("Refusing redirect to a non-HTTPS URL.", call. = FALSE)
  }
  base <- parse_download_url(current)
  if (is.null(base)) {
    stop("Cannot resolve redirect from ", current, call. = FALSE)
  }
  if (startsWith(location, "/")) {
    return(paste0("https://", base$host, location))
  }
  dir <- sub("/[^/]*$", "/", paste0(base$path, "/"))
  paste0("https://", base$host, dir, location)
}

#' Download a remote HTTPS URL to a local file
#'
#' @inheritParams safe_http_get
#' @return Invisibly, \code{dest}.
#' @keywords internal
safe_download_file <- function(
  url,
  dest,
  timeout = 60,
  extra_hosts = NULL
) {
  dest_dir <- dirname(dest)
  if (nzchar(dest_dir) && !dir.exists(dest_dir)) {
    dir.create(dest_dir, recursive = TRUE, showWarnings = FALSE)
  }
  resp <- tryCatch(
    safe_http_get(
      url,
      dest = dest,
      timeout = timeout,
      extra_hosts = extra_hosts
    ),
    error = function(e) {
      unlink(dest)
      stop(conditionMessage(e), call. = FALSE)
    }
  )
  if (httr::status_code(resp) >= 400L) {
    unlink(dest)
    stop(
      "Download failed (HTTP ", httr::status_code(resp), "): ", url,
      call. = FALSE
    )
  }
  if (!file.exists(dest) || !isTRUE(file.info(dest)$size > 0)) {
    unlink(dest)
    stop("Downloaded empty file from ", url, call. = FALSE)
  }
  invisible(dest)
}

#' HEAD an allowlisted HTTPS URL
#' @keywords internal
safe_http_head <- function(url, timeout = 8, extra_hosts = NULL) {
  assert_download_url_allowed(url, extra_hosts = extra_hosts)
  httr::HEAD(
    url,
    httr::user_agent("replicateEverything"),
    httr::timeout(timeout),
    httr::config(
      followlocation = 0L,
      maxfilesize = download_max_bytes(),
      maxfilesize_large = download_max_bytes()
    )
  )
}

#' Fetch HTTPS URL text
#' @keywords internal
safe_download_text <- function(url, timeout = 20, extra_hosts = NULL, accept = NULL) {
  resp <- safe_http_get(
    url,
    dest = NULL,
    timeout = timeout,
    extra_hosts = extra_hosts,
    accept = accept
  )
  if (httr::status_code(resp) >= 400L) {
    return(NULL)
  }
  httr::content(resp, as = "text", encoding = "UTF-8")
}
