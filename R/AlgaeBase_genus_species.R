#' List the species of one or more genera
#'
#' Returns every species-level record (species, subspecies, varieties, formae)
#' of each genus, with optional filters on the taxonomic status and the
#' habitat.
#'
#' @param genus Character vector of genus names.
#' @param accepted_only If `TRUE`, keep only the currently accepted names
#'   (records whose `scientificNameID` equals their `acceptedNameUsageID`;
#'   preliminary and uncertain names have no `acceptedNameUsageID` and are
#'   dropped). Default `FALSE`.
#' @param marine,freshwater,brackish,terrestrial `NULL` (default) to ignore the
#'   habitat, `TRUE` to keep only the species flagged for that habitat, `FALSE`
#'   to drop them. Several filters are combined with AND.
#' @param api_key AlgaeBase API key. Defaults to the environment variable
#'   `ALGAEBASE_API_KEY`.
#'
#' @return A tibble with `genus.query` (the input genus), `is_accepted`, and the
#'   AlgaeBase species columns. Empty if nothing matched.
#' @export
#'
#' @examples
#' \dontrun{
#' # Every accepted marine Chaetoceros
#' AlgaeBase_genus_species("Chaetoceros", accepted_only = TRUE, marine = TRUE)
#' }
AlgaeBase_genus_species <- function(genus,
                                    accepted_only = FALSE,
                                    marine = NULL, freshwater = NULL,
                                    brackish = NULL, terrestrial = NULL,
                                    api_key = Sys.getenv("ALGAEBASE_API_KEY")) {
  api_key <- ab_api_key(api_key)
  ab_check_input(genus, "genus")
  genus <- unique(stats::na.omit(trimws(as.character(genus))))

  rows <- lapply(genus, function(g) {
    recs <- ab_search("species", api_key, list(genus = g))
    if (is.null(recs)) {
      message("No AlgaeBase species for genus: ", g)
      return(NULL)
    }
    recs <- ab_ensure_cols(recs, c("genus", "scientificNameID", "acceptedNameUsageID"))
    recs <- recs[!is.na(recs$genus) & recs$genus == g, , drop = FALSE]
    if (nrow(recs) == 0) return(NULL)
    dplyr::bind_cols(tibble::tibble(genus.query = rep(g, nrow(recs))), recs)
  })
  out <- dplyr::bind_rows(rows)
  if (nrow(out) == 0) return(tibble::tibble())

  out$is_accepted <- dplyr::coalesce(out$scientificNameID == out$acceptedNameUsageID, FALSE)
  if (isTRUE(accepted_only)) out <- out[out$is_accepted, , drop = FALSE]

  filters <- list(isMarine = marine, isFreshwater = freshwater,
                  isBrackish = brackish, isTerrestrial = terrestrial)
  for (col in names(filters)) {
    want <- filters[[col]]
    if (is.null(want)) next
    flag <- if (col %in% names(out)) ab_as_flag(out[[col]]) else rep(FALSE, nrow(out))
    out <- out[flag == isTRUE(want), , drop = FALSE]
  }

  out <- dplyr::select(out, "genus.query", "is_accepted", dplyr::everything())
  ab_finalize(out)
}
