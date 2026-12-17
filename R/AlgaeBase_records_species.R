#' Retrieve species records from AlgaeBase
#'
#' Queries the AlgaeBase species endpoint for each name and, optionally, adds
#' the higher taxonomy (kingdom to family) of each genus. Returned records can
#' be filtered on their similarity to the query name, because AlgaeBase search
#' is permissive and often returns neighbouring names.
#'
#' Names are cleaned with the GBIF name parser before the query, so authorship
#' and year can be left in the input (e.g. `"Phaeocystis pouchetii (Hariot)
#' Lagerheim 1893"`).
#'
#' @param scientific_names Character vector of species names.
#' @param api_key AlgaeBase API key. Defaults to the environment variable
#'   `ALGAEBASE_API_KEY`.
#' @param offset Index of the first record returned for each name (default 0).
#' @param count Maximum number of records returned per name (default `Inf`,
#'   i.e. all). Pages of 50 records are requested until this number is reached.
#' @param threshold Maximum Levenshtein distance (number of edited characters)
#'   between the query and a returned name for the record to be kept.
#'   Distances are whole numbers, so `1` keeps names that differ by at most one
#'   character (default 1).
#' @param add_taxo If `TRUE` (default), add the kingdom, phylum, class, order
#'   and family of each genus.
#' @param apply_filter If `TRUE` (default), drop returned records whose name is
#'   further than `threshold` from the query.
#'
#' @return A tibble with one row per returned record (or one `"Not Found"` row
#'   per name with no record). Key columns: `raw.name` (the input), `status`
#'   (`"Found"` / `"Not Found"`), `need_taxo_update` (`TRUE` when the name is
#'   not the accepted one), `scientificName`, `acceptedNameUsage`, their IDs,
#'   the taxonomy and the AlgaeBase metadata.
#' @export
#'
#' @examples
#' \dontrun{
#' species_data <- AlgaeBase_records_species(
#'   c("Phaeocystis pouchetii", "Microcystis pulverea", "Chaetoceros gelida")
#' )
#' }
AlgaeBase_records_species <- function(scientific_names,
                                      api_key = Sys.getenv("ALGAEBASE_API_KEY"),
                                      offset = 0,
                                      count = Inf,
                                      threshold = 1,
                                      add_taxo = TRUE,
                                      apply_filter = TRUE) {
  api_key <- ab_api_key(api_key)
  ab_check_input(scientific_names)
  scientific_names <- as.character(scientific_names)
  canonical <- ab_canonical(scientific_names)

  # 1. One request per name -----------------------------------------------------
  rows <- purrr::map2(scientific_names, canonical, function(raw, query) {
    recs <- if (is.na(query)) NULL else
      ab_search("species", api_key, list(scientificname = query), offset = offset, count = count)
    if (is.null(recs)) {
      message("No AlgaeBase species record for: ", raw)
      return(tibble::tibble(raw.name = raw, query.name = query, status = "Not Found"))
    }
    recs$raw.name <- raw
    recs$query.name <- query
    recs$status <- "Found"
    recs
  })
  species_data <- ab_ensure_cols(dplyr::bind_rows(rows), ab_species_api_cols)

  # 2. Clean names ----------------------------------------------------------------
  species_data <- dplyr::mutate(
    species_data,
    acceptedNameUsagewithAuthorship = .data$acceptedNameUsage,
    scientificNamewithAuthorship = .data$scientificName,
    scientificName = ab_build_name(
      .data$genus, .data$specificEpithet,
      forma = .data$infraspecificEpithet_forma,
      subspecies = .data$infraspecificEpithet_subspecies,
      variety = .data$infraspecificEpithet_variety
    ),
    need_taxo_update = !is.na(.data$acceptedNameUsageID) &
      .data$acceptedNameUsageID != .data$scientificNameID,
    acceptedNameUsage = ab_canonical(.data$acceptedNameUsagewithAuthorship),
    acceptedNameUsageAuthorship = trimws(ifelse(
      is.na(.data$acceptedNameUsage) |
        !startsWith(.data$acceptedNameUsagewithAuthorship, .data$acceptedNameUsage),
      NA_character_,
      substring(.data$acceptedNameUsagewithAuthorship, nchar(.data$acceptedNameUsage) + 1)
    ))
  )

  # 3. Keep only the records close to the query --------------------------------
  if (isTRUE(apply_filter)) {
    keep <- ab_is_similar(species_data$scientificName, species_data$query.name, threshold)
    species_data <- species_data[keep, , drop = FALSE]
  }

  # 4. Higher taxonomy ------------------------------------------------------------
  if (isTRUE(add_taxo)) {
    taxo <- ab_genus_taxonomy(species_data$genus, api_key)
    species_data <- dplyr::left_join(species_data, taxo, by = "genus")
  }

  out <- dplyr::select(species_data, dplyr::any_of(ab_species_output_cols))
  ab_finalize(out)
}

# Columns that the species endpoint returns (after prefix removal).
ab_species_api_cols <- c(
  "URI", "bibliographicCitation", "creator", "modified", "acceptedNameUsage",
  "acceptedNameUsageID", "genus", "isFossil", "isFreshwater", "isMarine",
  "isTerrestrial", "isBrackish", "namePublishedInYear", "nomenclaturalStatus",
  "originalNameUsage", "originalNameUsageID", "parentNameUsageID",
  "scientificName", "scientificNameAuthorship", "scientificNameID",
  "specificEpithet", "taxonRank", "taxonomicStatus", "infraspecificEpithet",
  "infraspecificEpithet_forma", "infraspecificEpithet_subspecies",
  "infraspecificEpithet_variety"
)

# Column order of the output of AlgaeBase_records_species().
ab_species_output_cols <- c(
  "raw.name", "status", "need_taxo_update", "scientificName", "acceptedNameUsage",
  "scientificNameID", "acceptedNameUsageID",
  "kingdom", "phylum", "class", "order", "family", "genus",
  "specificEpithet", "infraspecificEpithet_forma", "infraspecificEpithet_subspecies",
  "infraspecificEpithet_variety", "infraspecificEpithet", "taxonRank", "taxonomicStatus",
  "scientificNamewithAuthorship", "scientificNameAuthorship",
  "acceptedNameUsagewithAuthorship", "acceptedNameUsageAuthorship",
  "isFossil", "isFreshwater", "isMarine", "isTerrestrial", "isBrackish",
  "URI", "bibliographicCitation", "creator", "modified", "namePublishedInYear",
  "nomenclaturalStatus", "originalNameUsage", "originalNameUsageID", "parentNameUsageID"
)
