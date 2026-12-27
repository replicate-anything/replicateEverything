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
#' Includes GitHub, the configured registry repo host, declared Dataverse /
#' ICPSR hosts, and \code{options(replicateEverything.download_allow_hosts)}.
#'
#' @param extra_hosts Optional extra hostnames (e.g. yaml \code{dataverse.server}).
#' @return Character vector of lowercase hostnames.
#' @keywords internal
download_allow_hosts <- function(extra_hosts = NULL) {
  extra <- as.character(unlist(
    c(
      extra_hosts,
      getOption("replicateEverything.download_allow_hosts", NULL)
    ),
    use.names = FALSE
  ))
  registry_repo <- getOption(
    "replicateEverything.registry_repo",
    "replicate-anything/registry"
  )
  hosts <- c(default_download_allow_hosts(), extra)
  hosts <- unique(tolower(trimws(hosts)))
  hosts[nzchar(hosts)]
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
#' @param extra_hosts Optional extra allowlisted hosts.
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
  allow <- download_allow_hosts(extra_hosts)
  host_ok <- parsed$host %in% allow
  if (!host_ok) {
    host_ok <- any(vapply(allow, function(h) {
      endsWith(parsed$host, paste0(".", h))
    }, logical(1)))
  }
  if (!isTRUE(host_ok)) {
    stop(
      "Download host is not allowlisted: ", parsed$host, ". ",
      "Allowed hosts are GitHub, the configured registry, and declared ",
      "Dataverse/ICPSR servers.",
      call. = FALSE
    )
  }
  invisible(url)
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
  headers <- list(`User-Agent` = "replicateEverything")
  if (!is.null(accept) && nzchar(as.character(accept[[1]]))) {
    headers$Accept <- as.character(accept[[1]])
  }
  for (i in seq_len(as.integer(max_redirects) + 1L)) {
    args <- list(
      url = current,
      httr::timeout(timeout),
      httr::config(followlocation = 0L),
      do.call(httr::add_headers, headers)
    )
    if (!is.null(dest)) {
      args <- c(args, list(httr::write_disk(dest, overwrite = TRUE)))
    }
    resp <- do.call(httr::GET, args)
    code <- httr::status_code(resp)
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
      if (isTRUE(sz > download_max_bytes())) {
        unlink(dest)
        stop("Download exceeded size limit: ", url, call. = FALSE)
      }
    } else if (is.null(dest)) {
      raw <- httr::content(resp, as = "raw")
      if (length(raw) > download_max_bytes()) {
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
    httr::config(followlocation = 0L)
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
