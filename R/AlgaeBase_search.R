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
#'   `isTerrestrial`. A value can start with an operator:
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
#'   A vector of several values is sent as `[in]`.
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
#' # Species described by Hasle between 1960 and 1980
#' AlgaeBase_search(scientificNameAuthorship = "[cn]Hasle",
#'                  namePublishedInYear = "[rn]1960,1980")
#'
#' # Records modified since the 1st of January 2025
#' AlgaeBase_search(modified = "[ge]2025-01-01", count = 200)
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
  recs <- ab_search(endpoint, api_key, criteria, offset = offset, count = count)
  if (is.null(recs)) {
    message("No AlgaeBase record matches these criteria.")
    return(tibble::tibble())
  }
  ab_finalize(recs)
}
