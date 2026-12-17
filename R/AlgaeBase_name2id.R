#' Find the AlgaeBase IDs of scientific names
#'
#' Names with one word are searched as genera, longer names as species. Only
#' the returned records whose name is within `threshold` edits of the query are
#' kept.
#'
#' @param scientific_names Character vector of genus or species names
#'   (authorship allowed).
#' @param api_key AlgaeBase API key. Defaults to the environment variable
#'   `ALGAEBASE_API_KEY`.
#' @param threshold Maximum Levenshtein distance between the query and a
#'   returned name (default 1).
#'
#' @return A tibble with `raw_name`, `scientificName`, `scientificNameID` and
#'   `acceptedNameUsageID`. A name can return several rows (homonyms, synonyms);
#'   a name with no match returns one row of `NA`.
#' @export
#'
#' @examples
#' \dontrun{
#' AlgaeBase_name2id(c("Phaeocystis pouchetii", "Alexandrium"))
#' }
AlgaeBase_name2id <- function(scientific_names,
                              api_key = Sys.getenv("ALGAEBASE_API_KEY"),
                              threshold = 1) {
  api_key <- ab_api_key(api_key)
  ab_check_input(scientific_names)
  scientific_names <- as.character(scientific_names)
  canonical <- ab_canonical(scientific_names)
  cols <- c("scientificName", "scientificNameID", "acceptedNameUsageID")

  rows <- purrr::map2(scientific_names, canonical, function(raw, query) {
    empty <- tibble::tibble(raw_name = raw, scientificName = NA_character_,
                            scientificNameID = NA_character_, acceptedNameUsageID = NA_character_)
    if (is.na(query)) return(empty)
    endpoint <- if (lengths(strsplit(query, "\\s+")) == 1) "genus" else "species"
    recs <- ab_search(endpoint, api_key, list(scientificname = query))
    if (is.null(recs)) {
      message("No AlgaeBase record for: ", raw)
      return(empty)
    }
    recs <- ab_ensure_cols(recs, c(cols, "genus", "specificEpithet", "infraspecificEpithet_forma",
                                   "infraspecificEpithet_subspecies", "infraspecificEpithet_variety"))
    # Rebuild the name from its parts (no authorship), as AlgaeBase_records_species() does.
    recs$scientificName <- if (endpoint == "genus") {
      ifelse(is.na(recs$genus), ab_strip_authorship(recs$scientificName), recs$genus)
    } else {
      ab_build_name(recs$genus, recs$specificEpithet, recs$infraspecificEpithet_forma,
                    recs$infraspecificEpithet_subspecies, recs$infraspecificEpithet_variety)
    }
    recs <- recs[ab_is_similar(recs$scientificName, query, threshold) & !is.na(recs$scientificName), cols, drop = FALSE]
    if (nrow(recs) == 0) return(empty)
    dplyr::bind_cols(tibble::tibble(raw_name = rep(raw, nrow(recs))), recs)
  })

  ab_finalize(dplyr::distinct(dplyr::bind_rows(rows)))
}
