#' List the synonyms of species
#'
#' For each species, finds its accepted name, then every AlgaeBase name that
#' points to that accepted name (the accepted name itself and its synonyms).
#' Give either AlgaeBase IDs or scientific names.
#'
#' The AlgaeBase API cannot search on `acceptedNameUsageID`, so candidates are
#' the species of the same genera and the species sharing the same specific
#' epithet (which covers homotypic synonyms, i.e. recombinations). A
#' heterotypic synonym with both another genus and another epithet can be
#' missed.
#'
#' @param ids AlgaeBase species IDs (`scientificNameID`), e.g. from
#'   [AlgaeBase_name2id()].
#' @param names Scientific names; they are first converted to IDs with
#'   [AlgaeBase_name2id()]. Ignored when `ids` is given.
#' @param api_key AlgaeBase API key. Defaults to the environment variable
#'   `ALGAEBASE_API_KEY`.
#'
#' @return A tibble with `query`, `query_ID`, `accepted_ID`, `is_accepted`
#'   and the AlgaeBase species columns of every name linked to the accepted
#'   name. Empty if nothing was found.
#' @export
#'
#' @examples
#' \dontrun{
#' AlgaeBase_synonyms(names = "Phaeocystis pouchetii")
#' }
AlgaeBase_synonyms <- function(ids = NULL, names = NULL,
                               api_key = Sys.getenv("ALGAEBASE_API_KEY")) {
  api_key <- ab_api_key(api_key)
  if (is.null(ids) && is.null(names)) {
    stop("Give `ids` or `names`.", call. = FALSE)
  }
  if (is.null(ids)) {
    ab_check_input(names, "names")
    found <- AlgaeBase_name2id(names, api_key = api_key)
    found <- found[!is.na(found$scientificNameID), , drop = FALSE]
    found <- found[!duplicated(found$raw_name), , drop = FALSE]
    queries <- found$raw_name
    ids <- found$scientificNameID
    if (length(ids) == 0) {
      message("None of the names was found in AlgaeBase.")
      return(tibble::tibble())
    }
  } else {
    ab_check_input(ids, "ids")
    queries <- as.character(ids)
  }

  rows <- purrr::map2(queries, as.character(ids), function(query, id) {
    rec <- ab_get_by_id("species", id, api_key)
    if (is.null(rec)) {
      message("No AlgaeBase species record for ID: ", id)
      return(NULL)
    }
    accepted <- if ("acceptedNameUsageID" %in% names(rec)) rec$acceptedNameUsageID[1] else NA
    if (is.na(accepted) || !nzchar(accepted)) accepted <- id
    acc_rec <- if (identical(as.character(accepted), as.character(id))) rec else
      ab_get_by_id("species", accepted, api_key)
    if (is.null(acc_rec)) acc_rec <- rec
    recs <- ab_synonym_candidates(list(rec, acc_rec), api_key)
    recs <- ab_ensure_cols(recs, c("scientificNameID", "acceptedNameUsageID"))
    recs <- recs[recs$scientificNameID %in% accepted |
                   (!is.na(recs$acceptedNameUsageID) & recs$acceptedNameUsageID %in% accepted), , drop = FALSE]
    if (nrow(recs) == 0) recs <- acc_rec
    dplyr::bind_cols(
      tibble::tibble(query = rep(query, nrow(recs)), query_ID = rep(id, nrow(recs)),
                     accepted_ID = rep(as.character(accepted), nrow(recs))),
      recs
    )
  })
  out <- dplyr::bind_rows(rows)
  if (nrow(out) == 0) return(tibble::tibble())
  out$is_accepted <- dplyr::coalesce(out$scientificNameID == out$accepted_ID, FALSE)
  out <- dplyr::select(out, "query", "query_ID", "accepted_ID", "is_accepted", dplyr::everything())
  ab_finalize(out)
}

#' Candidate synonyms: same genera and same specific epithets as the records
#' @noRd
ab_synonym_candidates <- function(records, api_key) {
  get <- function(field) unique(stats::na.omit(unlist(lapply(records, function(r) r[[field]]))))
  queries <- c(
    lapply(get("genus"), function(g) list(genus = g)),
    lapply(get("specificEpithet"), function(e) list(specificEpithet = e))
  )
  found <- lapply(queries, function(q) ab_search("species", api_key, q))
  out <- dplyr::bind_rows(c(found, records))
  out <- ab_ensure_cols(out, "scientificNameID")
  out[!duplicated(out$scientificNameID), , drop = FALSE]
}
