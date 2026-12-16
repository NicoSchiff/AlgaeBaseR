#' Correct scientific names against Dyntaxa
#'
#' Each name is compared to the Dyntaxa list. Exact matches are kept; otherwise
#' the *closest* Dyntaxa name within `threshold` edits is returned.
#'
#' @param names Character vector of scientific names.
#' @param threshold Maximum Levenshtein distance (number of edited characters)
#'   for a correction (default 1).
#' @param reference Optional data frame returned by [download_dyntaxa_biota()],
#'   to avoid downloading it at every call.
#'
#' @return A data frame with `reported_ScientificName` and
#'   `corrected_ScientificName` (`NA` when no name is close enough).
#' @export
#'
#' @examples
#' \dontrun{
#' correct_scientific_names_with_dyntaxa(c("Thalassiothrix nitzschioides", "Azadiium concinnum"),
#'                                       threshold = 2)
#' }
correct_scientific_names_with_dyntaxa <- function(names, threshold = 1, reference = NULL) {
  ab_check_names_chr(names)
  if (is.null(reference)) reference <- download_dyntaxa_biota()
  data.frame(
    reported_ScientificName = names,
    corrected_ScientificName = ab_closest_match(enc2utf8(names), enc2utf8(reference$ScientificName), threshold),
    stringsAsFactors = FALSE
  )
}

#' Correct scientific names against the Nordic Microalgae checklist
#'
#' @inheritParams correct_scientific_names_with_dyntaxa
#' @param reference Optional data frame returned by
#'   [download_nordic_microalgae()], to avoid downloading it at every call.
#'
#' @inherit correct_scientific_names_with_dyntaxa return
#' @export
#'
#' @examples
#' \dontrun{
#' correct_scientific_names_with_nordic(c("Apediniella spinifera"), threshold = 2)
#' }
correct_scientific_names_with_nordic <- function(names, threshold = 1, reference = NULL) {
  ab_check_names_chr(names)
  if (is.null(reference)) reference <- download_nordic_microalgae()
  data.frame(
    reported_ScientificName = names,
    corrected_ScientificName = ab_closest_match(enc2utf8(names), enc2utf8(reference$scientific_name), threshold),
    stringsAsFactors = FALSE
  )
}

#' Correct scientific names with Dyntaxa, Nordic Microalgae and WoRMS
#'
#' Each name is matched against Dyntaxa and Nordic Microalgae (closest name
#' within `threshold` edits). Names that neither list can correct are then
#' sent to the WoRMS TAXAMATCH service (needs the `worrms` package).
#'
#' @inheritParams correct_scientific_names_with_dyntaxa
#' @param threshold Maximum Levenshtein distance for Dyntaxa and Nordic
#'   Microalgae (default 4.5, i.e. up to 4 edits).
#' @param use_worms If `TRUE` (default), query WoRMS for the names that are
#'   still unmatched.
#' @param dyntaxa,nordic Optional data frames from [download_dyntaxa_biota()]
#'   and [download_nordic_microalgae()].
#'
#' @return A data frame with `reported_ScientificName`, one column per source
#'   (`corrected_ScientificName_Dyntaxa`, `corrected_ScientificName_Nordic`,
#'   `corrected_ScientificName_WoRMS`), and the retained correction
#'   `corrected_ScientificName` with its `source` (first of Dyntaxa, Nordic,
#'   WoRMS that matched).
#' @export
#'
#' @examples
#' \dontrun{
#' names <- c("Thalassiothrix nitzschioides", "Apediniella spinifera", "Azadiium concinnum")
#' correct_scientific_names(names)
#' }
correct_scientific_names <- function(names, threshold = 4.5, use_worms = TRUE,
                                     dyntaxa = NULL, nordic = NULL) {
  ab_check_names_chr(names)
  names <- enc2utf8(names)
  if (is.null(dyntaxa)) dyntaxa <- download_dyntaxa_biota()
  if (is.null(nordic)) nordic <- download_nordic_microalgae()

  from_dyntaxa <- ab_closest_match(names, enc2utf8(dyntaxa$ScientificName), threshold)
  from_nordic <- ab_closest_match(names, enc2utf8(nordic$scientific_name), threshold)

  from_worms <- rep(NA_character_, length(names))
  todo <- which(is.na(from_dyntaxa) & is.na(from_nordic) & !is.na(names))
  if (isTRUE(use_worms) && length(todo) > 0) {
    if (requireNamespace("worrms", quietly = TRUE)) {
      from_worms[todo] <- vapply(names[todo], ab_worms_match, character(1), USE.NAMES = FALSE)
    } else {
      message("Install the 'worrms' package to also match names against WoRMS.")
    }
  }

  corrected <- dplyr::coalesce(from_dyntaxa, from_nordic, from_worms)
  source <- dplyr::case_when(
    !is.na(from_dyntaxa) ~ "Dyntaxa",
    !is.na(from_nordic) ~ "Nordic Microalgae",
    !is.na(from_worms) ~ "WoRMS",
    TRUE ~ NA_character_
  )

  data.frame(
    reported_ScientificName = names,
    corrected_ScientificName = corrected,
    source = source,
    corrected_ScientificName_Dyntaxa = from_dyntaxa,
    corrected_ScientificName_Nordic = from_nordic,
    corrected_ScientificName_WoRMS = from_worms,
    stringsAsFactors = FALSE
  )
}

#' Best WoRMS TAXAMATCH name for one name, or NA
#' @noRd
ab_worms_match <- function(name) {
  res <- tryCatch(worrms::wm_records_taxamatch(name), error = function(e) NULL)
  if (!is.list(res) || length(res) == 0) return(NA_character_)
  first <- res[[1]]
  if (!is.data.frame(first) || !"scientificname" %in% names(first) || nrow(first) == 0) {
    return(NA_character_)
  }
  as.character(first$scientificname[1])
}

#' @noRd
ab_check_names_chr <- function(names) {
  if (!is.character(names)) stop("`names` must be a character vector.", call. = FALSE)
  invisible(names)
}
