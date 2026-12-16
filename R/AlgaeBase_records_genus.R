#' Retrieve genus records from AlgaeBase
#'
#' @param scientific_genus Character vector of genus names (authorship allowed).
#' @param api_key AlgaeBase API key. Defaults to the environment variable
#'   `ALGAEBASE_API_KEY`.
#'
#' @return A tibble with every genus record returned by AlgaeBase. The first
#'   column, `parse.name`, is the input name; genera with no record get a single
#'   row with `status = "Not Found"`.
#' @export
#'
#' @examples
#' \dontrun{
#' AlgaeBase_records_genus(c("Phaeocystis", "Alexandrium"))
#' }
AlgaeBase_records_genus <- function(scientific_genus, api_key = Sys.getenv("ALGAEBASE_API_KEY")) {
  api_key <- ab_api_key(api_key)
  ab_check_input(scientific_genus, "scientific_genus")
  scientific_genus <- as.character(scientific_genus)
  canonical <- ab_canonical(scientific_genus)

  rows <- purrr::map2(scientific_genus, canonical, function(raw, query) {
    recs <- if (is.na(query)) NULL else ab_search("genus", api_key, list(scientificname = query))
    if (is.null(recs)) {
      message("No AlgaeBase genus record for: ", raw)
      return(tibble::tibble(parse.name = raw, status = "Not Found"))
    }
    recs$parse.name <- raw
    recs$status <- "Found"
    recs
  })

  out <- dplyr::bind_rows(rows)
  out <- dplyr::select(out, "parse.name", "status", dplyr::everything())
  ab_finalize(out)
}
