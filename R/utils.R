# Internal helpers shared by every function of the package.
# None of these are exported.

# ---- API access --------------------------------------------------------------

#' Base URL of the AlgaeBase API
#'
#' Can be overridden with `options(AlgaeBaseR.base_url = "...")`, e.g. when a
#' new API version is released.
#' @noRd
ab_base_url <- function() {
  getOption("AlgaeBaseR.base_url", "https://api.algaebase.org/v1.3")
}

#' Check and return the API key
#' @noRd
ab_api_key <- function(api_key = Sys.getenv("ALGAEBASE_API_KEY")) {
  if (is.null(api_key) || length(api_key) != 1 || is.na(api_key) || !nzchar(api_key)) {
    stop(
      "An AlgaeBase API key is required. Pass it with `api_key = ` or set the ",
      "environment variable ALGAEBASE_API_KEY (e.g. in ~/.Renviron).",
      call. = FALSE
    )
  }
  api_key
}

#' Check that a vector of names or IDs is usable
#' @noRd
ab_check_input <- function(x, arg = "scientific_names") {
  if (length(x) == 0 || all(is.na(x))) {
    stop("`", arg, "` must contain at least one non-missing value.", call. = FALSE)
  }
  invisible(x)
}

#' Send one GET request to the AlgaeBase API
#'
#' Retries transient failures (429, 503, network errors) and throttles calls so
#' that long name lists do not hammer the server.
#'
#' @param path Path below the base URL, e.g. "species" or "genus/1234".
#' @param query Named list of query parameters.
#' @return The parsed JSON body (a list), or `NULL` when the record does not
#'   exist (404) or the request failed (a warning is then raised).
#' @noRd
ab_request <- function(path, api_key, query = list()) {
  req <- httr2::request(ab_base_url())
  req <- httr2::req_url_path_append(req, path)
  if (length(query) > 0) req <- httr2::req_url_query(req, !!!query)
  req <- httr2::req_headers(req, abapikey = api_key, .redact = "abapikey")
  req <- httr2::req_user_agent(req, "AlgaeBaseR (https://github.com/NicoSchiff/AlgaeBaseR)")
  req <- httr2::req_retry(req, max_tries = 3)
  req <- httr2::req_throttle(req, rate = getOption("AlgaeBaseR.rate", 5))
  req <- httr2::req_error(req, is_error = function(resp) FALSE)

  resp <- tryCatch(httr2::req_perform(req), error = function(e) {
    warning("AlgaeBase request to '", path, "' failed: ", conditionMessage(e), call. = FALSE)
    NULL
  })
  if (is.null(resp)) return(NULL)

  status <- httr2::resp_status(resp)
  if (status == 404) return(NULL)
  if (status == 401 || status == 403) {
    stop("AlgaeBase refused the API key (HTTP ", status, ").", call. = FALSE)
  }
  if (status >= 400) {
    warning("AlgaeBase returned HTTP ", status, " for '", path, "'.", call. = FALSE)
    return(NULL)
  }
  httr2::resp_body_json(resp, simplifyVector = TRUE)
}

#' Number of records requested per page (the API caps it at 50)
#' @noRd
ab_page_size <- function() {
  getOption("AlgaeBaseR.page_size", 50)
}

#' Format one query value for the API
#'
#' - `"[op]value"` keeps the operator unescaped and escapes the value
#'   (e.g. `"[cn]Guiry"`, `"[in]a,b"`, `"[rn]1900,1950"`);
#' - logicals become `"true"` / `"false"`;
#' - any other value is escaped by httr2.
#' @noRd
ab_query_value <- function(x) {
  if (inherits(x, "AsIs")) return(x)
  if (is.logical(x)) x <- tolower(as.character(x))
  x <- as.character(x)
  if (length(x) == 0 || all(is.na(x))) {
    stop("Query values cannot be empty or NA.", call. = FALSE)
  }
  esc_list <- function(v) paste(vapply(v, curl::curl_escape, character(1)), collapse = ",")
  if (length(x) > 1) {
    stop("Give one value per criterion (AlgaeBase_search() accepts a vector for one criterion).",
         call. = FALSE)
  }

  m <- regmatches(x, regexec("^\\[([A-Za-z]{2})\\](.*)$", x))[[1]]
  if (length(m) == 0) return(x)
  op <- tolower(m[2])
  if (!op %in% ab_operators) {
    stop("Unknown AlgaeBase operator [", m[2], "]. Use one of: ",
         paste0("[", ab_operators, "]", collapse = " "), call. = FALSE)
  }
  value <- if (op %in% c("in", "ni", "rn")) esc_list(trimws(strsplit(m[3], ",")[[1]])) else curl::curl_escape(m[3])
  I(paste0("[", op, "]", value))
}

ab_operators <- c("cn", "nc", "bw", "ew", "eq", "ne", "lt", "gt", "le", "ge", "rn", "in", "ni")

#' Format a whole query: drop the deprecated `dwc:`/`dcterms:` prefixes,
#' lowercase the field names and format each value
#' @noRd
ab_format_query <- function(query) {
  if (length(query) == 0) return(list())
  if (is.null(names(query)) || any(!nzchar(names(query)))) {
    stop("Every search criterion must be named, e.g. `genus = \"Chaetoceros\"`.", call. = FALSE)
  }
  # The API only recognises lowercase field names (e.g. specificepithet).
  names(query) <- tolower(sub("^(dwc|dcterms):", "", names(query)))
  lapply(query, ab_query_value)
}

#' Fetch a search endpoint, following the pages, as a character tibble
#'
#' The API returns at most 50 records per request, so this function keeps
#' asking for the next page until `count` records were read or none are left.
#'
#' @param offset Index of the first record to return.
#' @param count Maximum number of records to return (`Inf` = all).
#' @return A tibble, or `NULL` when nothing was found.
#' @noRd
ab_search <- function(path, api_key, query = list(), offset = 0, count = Inf) {
  query <- ab_format_query(query)
  page_size <- ab_page_size()
  pages <- list()
  got <- 0
  off <- offset
  repeat {
    n <- min(page_size, count - got)
    if (n <= 0) break
    body <- ab_request(path, api_key, c(query, list(offset = off, count = n)))
    recs <- if (is.list(body)) body$result else NULL
    if (is.null(recs) || NROW(recs) == 0) break
    pages[[length(pages) + 1]] <- ab_as_chr_tibble(recs)
    got <- got + NROW(recs)
    off <- off + NROW(recs)

    total <- suppressWarnings(as.numeric(body[["_pagination"]][["_total_number_of_results"]]))
    if (length(total) == 1 && !is.na(total) && off >= total) break
    if (NROW(recs) < n) break
  }
  if (length(pages) == 0) return(NULL)
  ab_clean_cols(dplyr::bind_rows(pages))
}

#' TRUE for the values the API uses for "yes" (true, 1, yes)
#' @noRd
ab_as_flag <- function(x) {
  tolower(trimws(as.character(x))) %in% c("true", "t", "1", "yes", "y")
}

#' Fetch a record by ID (species/{id} or genus/{id}) as a one-row tibble
#' @noRd
ab_get_by_id <- function(path, id, api_key) {
  body <- ab_request(paste0(path, "/", utils::URLencode(as.character(id), reserved = TRUE)), api_key)
  if (is.null(body) || length(body) == 0) return(NULL)
  flat <- unlist(body)
  ab_clean_cols(tibble::as_tibble(as.list(flat)))
}

# ---- Data cleaning -----------------------------------------------------------

#' Turn any data frame / list of records into an all-character tibble
#'
#' Every column is stored as character so that rows coming from different
#' requests can always be bound together; `ab_finalize()` restores the types.
#' @noRd
ab_as_chr_tibble <- function(x) {
  x <- as.data.frame(x, stringsAsFactors = FALSE, optional = TRUE)
  x[] <- lapply(x, function(col) {
    if (is.list(col)) {
      vapply(col, function(v) {
        v <- unlist(v)
        if (length(v) == 0) NA_character_ else paste(v, collapse = "; ")
      }, character(1))
    } else {
      as.character(col)
    }
  })
  tibble::as_tibble(x, .name_repair = "minimal")
}

#' Remove the `details.`, `classification.`, `dwc:` and `dcterms:` prefixes
#' @noRd
ab_clean_cols <- function(df) {
  nm <- names(df)
  nm <- sub("^(details|classification)\\.", "", nm)
  nm <- sub("^(dwc|dcterms):", "", nm)
  names(df) <- make.unique(nm, sep = "_")
  df
}

#' Add the missing columns (filled with NA) so that `select()` never fails
#' @noRd
ab_ensure_cols <- function(df, cols) {
  missing <- setdiff(cols, names(df))
  for (col in missing) df[[col]] <- NA_character_
  df
}

#' Restore column types (numbers, logicals) after binding character rows
#' @noRd
ab_finalize <- function(df) {
  df[] <- lapply(df, function(col) {
    if (is.character(col)) utils::type.convert(col, as.is = TRUE) else col
  })
  tibble::as_tibble(df)
}

#' Replace empty strings by NA in the character columns of a data frame
#' @noRd
ab_blank_to_na <- function(df) {
  df[] <- lapply(df, function(col) {
    if (is.character(col)) col[!is.na(col) & col == ""] <- NA_character_
    col
  })
  df
}

# ---- Scientific names --------------------------------------------------------

#' Canonical name (no authorship, no year) of scientific names
#'
#' Uses the GBIF name parser (`rgbif::name_parse()`). When parsing fails or no
#' canonical name is returned, the trimmed input is kept.
#' @noRd
ab_canonical <- function(x) {
  x <- as.character(x)
  out <- rep(NA_character_, length(x))
  cleaned <- trimws(gsub("Unknown [Aa]uthority", "", x))
  ok <- !is.na(cleaned) & nzchar(cleaned)
  if (!any(ok)) return(out)

  u <- unique(cleaned[ok])
  parsed <- tryCatch(rgbif::name_parse(u), error = function(e) NULL)
  canon <- rep(NA_character_, length(u))
  if (!is.null(parsed) && all(c("scientificname", "canonicalnamewithmarker") %in% names(parsed))) {
    canon <- parsed$canonicalnamewithmarker[match(u, parsed$scientificname)]
  }
  canon <- ifelse(is.na(canon) | !nzchar(canon), ab_strip_authorship(u), canon)
  out[ok] <- canon[match(cleaned[ok], u)]
  out
}

#' Offline fallback: drop the authorship and year of scientific names
#'
#' Keeps the genus, then the following lowercase words (epithets) and rank
#' markers (var., f., subsp.); stops at the first other word, e.g. "(Hariot)"
#' or "Lagerheim".
#' @noRd
ab_strip_authorship <- function(x) {
  vapply(strsplit(trimws(x), "\\s+"), function(w) {
    if (length(w) <= 1) return(paste(w, collapse = ""))
    keep <- w[1]
    for (word in w[-1]) {
      if (grepl("^[a-z][a-z-]*\\.?$", word)) keep <- c(keep, word) else break
    }
    paste(keep, collapse = " ")
  }, character(1), USE.NAMES = FALSE)
}

#' Rebuild a scientific name from its parts (genus, epithet, infraspecific rank)
#' @noRd
ab_build_name <- function(genus, epithet, forma = NA, subspecies = NA, variety = NA) {
  base <- ifelse(
    is.na(genus), NA_character_,
    trimws(paste(genus, ifelse(is.na(epithet), "", epithet)))
  )
  dplyr::case_when(
    is.na(base) ~ NA_character_,
    !is.na(variety) ~ paste(base, "var.", variety),
    !is.na(subspecies) ~ paste(base, "subsp.", subspecies),
    !is.na(forma) ~ paste(base, "f.", forma),
    TRUE ~ base
  )
}

#' Is `name` within `threshold` Levenshtein edits of `target`?
#'
#' Missing values are kept (TRUE) so that "not found" rows are not dropped.
#' @noRd
ab_is_similar <- function(name, target, threshold) {
  d <- stringdist::stringdist(name, target, method = "lv")
  is.na(name) | is.na(target) | d <= threshold
}

#' Closest name of a reference list within a distance threshold
#'
#' Exact matches are returned as is; otherwise the *closest* reference name
#' within `threshold` edits (Levenshtein) is returned, or NA.
#' @noRd
ab_closest_match <- function(names, reference, threshold) {
  reference <- unique(stats::na.omit(as.character(reference)))
  idx <- stringdist::amatch(names, reference, method = "lv", maxDist = threshold)
  exact <- names %in% reference
  out <- reference[idx]
  out[exact] <- names[exact]
  out
}

# ---- Genus taxonomy ----------------------------------------------------------

#' Higher taxonomy (kingdom to family) of a set of genera
#'
#' One row per genus, so that joining it never duplicates rows.
#' @noRd
ab_genus_taxonomy <- function(genera, api_key) {
  ranks <- c("kingdom", "phylum", "class", "order", "family", "genus")
  genera <- unique(stats::na.omit(genera))
  if (length(genera) == 0) {
    return(tibble::as_tibble(stats::setNames(rep(list(character()), length(ranks)), ranks)))
  }
  rows <- lapply(genera, function(g) {
    recs <- ab_search("genus", api_key, list(scientificname = g))
    if (is.null(recs)) {
      message("No AlgaeBase genus record for: ", g)
      return(tibble::tibble(genus = g))
    }
    recs <- ab_ensure_cols(recs, ranks)
    exact <- recs[!is.na(recs$genus) & recs$genus == g, , drop = FALSE]
    if (nrow(exact) > 0) recs <- exact
    recs$genus <- g
    recs[1, ranks]
  })
  out <- ab_ensure_cols(dplyr::bind_rows(rows), ranks)
  out[, ranks]
}

# ---- Downloads ---------------------------------------------------------------

#' Download a tab-delimited text file and read it into a data frame
#'
#' @param req An httr2 request.
#' @param file_name Name used when `write = TRUE`.
#' @noRd
ab_download_table <- function(req, save_dir, write, file_name, what) {
  req <- httr2::req_user_agent(req, "AlgaeBaseR (https://github.com/NicoSchiff/AlgaeBaseR)")
  req <- httr2::req_retry(req, max_tries = 3)
  resp <- tryCatch(httr2::req_perform(req), error = function(e) {
    stop("Download of ", what, " failed: ", conditionMessage(e), call. = FALSE)
  })
  # Some lists (e.g. Dyntaxa) are Latin-1, others UTF-8: detect and convert.
  text <- rawToChar(httr2::resp_body_raw(resp))
  if (!validUTF8(text)) text <- iconv(text, from = "latin1", to = "UTF-8")
  Encoding(text) <- "UTF-8"
  text <- sub("^\ufeff", "", text)

  df <- utils::read.delim(
    text = text, header = TRUE, stringsAsFactors = FALSE,
    quote = "", comment.char = "", encoding = "UTF-8", check.names = FALSE
  )
  df <- ab_blank_to_na(df)

  if (isTRUE(write)) {
    dir.create(save_dir, showWarnings = FALSE, recursive = TRUE)
    path <- file.path(save_dir, file_name)
    writeLines(text, con = path, useBytes = TRUE)
    message(what, " saved to: ", path)
  }
  df
}
