#' Search AlgaeBase with any criteria
#'
#' Flexible access to the AlgaeBase species and genus endpoints: every field of
#' the API can be used as a search criterion, with the API comparison
#' operators. All pages of results are read (the API returns at most 50
#' records per request).
#'
#' @param endpoint `"species"` (default) or `"genus"`.
#' @param ... Search criteria, as `field = value`. Field names are those of
#'   the AlgaeBase API, without the `dwc:`/`dcterms:` prefixes, e.g. `genus`,
#'   `specificEpithet`, `scientificName`, `creator`, `modified`,
#'   `namePublishedInYear`, `taxonRank`, `taxonomicStatus`,
#'   `acceptedNameUsageID`, `isMarine`, `isFreshwater`, `isBrackish`,
#'   `isTerrestrial` (case does not matter). A value can start with an
#'   operator:
#'
#'   | Operator | Meaning |
#'   |---|---|
#'   | `[eq]` / `[ne]` | equal / not equal |
#'   | `[cn]` / `[nc]` | contains / does not contain |
#'   | `[bw]` / `[ew]` | begins / ends with |
#'   | `[lt]` `[gt]` `[le]` `[ge]` | less / greater than (or equal) |
#'   | `[rn]` | range, e.g. `"[rn]1900,1950"` |
#'   | `[in]` / `[ni]` | in / not in a comma-separated list |
#'
#'   In December 2026 the API answered `[rn]` and `[in]` with an error (HTTP
#'   500); combine `[ge]` and `[le]` on two calls instead. One criterion can
#'   hold a vector of values: each value is searched in turn and the results
#'   are bound together (logical OR).
#' @param api_key AlgaeBase API key. Defaults to the environment variable
#'   `ALGAEBASE_API_KEY`.
#' @param offset Index of the first record returned (default 0).
#' @param count Maximum number of records returned (default `Inf`, i.e. all).
#'
#' @return A tibble of records (column prefixes removed), empty if nothing
#'   matched.
#' @export
#'
#' @examples
#' \dontrun{
#' # Species described by Hasle since 1960
#' AlgaeBase_search(scientificNameAuthorship = "[cn]Hasle",
#'                  namePublishedInYear = "[ge]1960")
#'
#' # Records modified since the 1st of January 2025
#' AlgaeBase_search(modified = "[ge]2025-01-01", count = 200)
#'
#' # Several genera at once (one search per genus)
#' AlgaeBase_search(genus = c("Phaeocystis", "Alexandrium"), taxonomicStatus = "C")
#'
#' # Genera whose name begins with "Pseudo"
#' AlgaeBase_search("genus", genus = "[bw]Pseudo")
#' }
AlgaeBase_search <- function(endpoint = c("species", "genus"), ...,
                             api_key = Sys.getenv("ALGAEBASE_API_KEY"),
                             offset = 0, count = Inf) {
  endpoint <- match.arg(endpoint)
  api_key <- ab_api_key(api_key)
  criteria <- list(...)
  if (length(criteria) == 0) {
    stop("Give at least one search criterion, e.g. `genus = \"Chaetoceros\"`.", call. = FALSE)
  }
  if (is.null(names(criteria)) || any(!nzchar(names(criteria)))) {
    stop("Every search criterion must be named, e.g. `genus = \"Chaetoceros\"`.", call. = FALSE)
  }

  # The API answers [in] with an error, so a vector is searched value by value.
  multi <- names(criteria)[lengths(criteria) > 1]
  if (length(multi) > 1) {
    stop("Only one criterion can hold several values (here: ", paste(multi, collapse = ", "), ").",
         call. = FALSE)
  }
  if (length(multi) == 1) {
    pieces <- lapply(criteria[[multi]], function(v) {
      one <- criteria
      one[[multi]] <- v
      ab_search(endpoint, api_key, one, offset = offset, count = count)
    })
    recs <- dplyr::bind_rows(pieces)
    if (nrow(recs) == 0) recs <- NULL
  } else {
    recs <- ab_search(endpoint, api_key, criteria, offset = offset, count = count)
  }
  if (is.null(recs)) {
    message("No AlgaeBase record matches these criteria.")
    return(tibble::tibble())
  }
  ab_finalize(recs)
}
