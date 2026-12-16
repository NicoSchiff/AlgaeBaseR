#' Retrieve AlgaeBase species records entered by a given creator
#'
#' Searches the species records whose `creator` field begins with the given
#' text (AlgaeBase `[bw]` operator).
#'
#' @param creator Character vector of creator names, or the beginning of them
#'   (e.g. `"M.D. Guiry"`).
#' @param api_key AlgaeBase API key. Defaults to the environment variable
#'   `ALGAEBASE_API_KEY`.
#' @param offset Pagination offset passed to the API (default 0).
#' @param count Maximum number of records returned per creator (default 100000).
#'
#' @return A tibble of species records, with a `creator.query` column holding
#'   the input. Empty if nothing was found.
#' @export
#'
#' @examples
#' \dontrun{
#' AlgaeBase_records_creator("M.D. Guiry", count = 100)
#' }
AlgaeBase_records_creator <- function(creator,
                                      api_key = Sys.getenv("ALGAEBASE_API_KEY"),
                                      offset = 0,
                                      count = 100000) {
  api_key <- ab_api_key(api_key)
  ab_check_input(creator, "creator")

  rows <- lapply(as.character(creator), function(who) {
    # I() keeps the "[bw]" operator unescaped, as the API expects it.
    query <- list(creator = I(paste0("[bw]", curl::curl_escape(who))), offset = offset, count = count)
    recs <- ab_search("species", api_key, query)
    if (is.null(recs)) {
      message("No AlgaeBase record for creator: ", who)
      return(NULL)
    }
    dplyr::bind_cols(tibble::tibble(creator.query = rep(who, nrow(recs))), recs)
  })

  out <- dplyr::bind_rows(rows)
  if (nrow(out) == 0) return(tibble::tibble())
  ab_finalize(out)
}
