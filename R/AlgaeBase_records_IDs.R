#' Retrieve species records from AlgaeBase by ID
#'
#' @param scientific_species_IDs Vector of AlgaeBase species IDs
#'   (`scientificNameID`).
#' @param api_key AlgaeBase API key. Defaults to the environment variable
#'   `ALGAEBASE_API_KEY`.
#' @param add_taxo If `TRUE` (default), add the kingdom, phylum, class, order
#'   and family of each genus.
#'
#' @return A tibble with one row per ID. `raw_ID` is the input ID; IDs with no
#'   record get `status = "Not Found"`.
#' @export
#'
#' @examples
#' \dontrun{
#' AlgaeBase_records_IDs(c(52715, 43614))
#' }
AlgaeBase_records_IDs <- function(scientific_species_IDs,
                                  api_key = Sys.getenv("ALGAEBASE_API_KEY"),
                                  add_taxo = TRUE) {
  api_key <- ab_api_key(api_key)
  ab_check_input(scientific_species_IDs, "scientific_species_IDs")

  rows <- lapply(scientific_species_IDs, function(id) {
    rec <- if (is.na(id)) NULL else ab_get_by_id("species", id, api_key)
    if (is.null(rec)) {
      message("No AlgaeBase species record for ID: ", id)
      return(tibble::tibble(raw_ID = as.character(id), status = "Not Found"))
    }
    dplyr::bind_cols(tibble::tibble(raw_ID = as.character(id), status = "Found"), rec)
  })
  out <- ab_ensure_cols(dplyr::bind_rows(rows), "genus")

  if (isTRUE(add_taxo)) {
    taxo <- ab_genus_taxonomy(out$genus, api_key)
    # Keep the species columns when the record already carries a rank.
    taxo <- taxo[, c("genus", setdiff(names(taxo), names(out))), drop = FALSE]
    out <- dplyr::left_join(out, taxo, by = "genus")
  }
  ab_finalize(out)
}
