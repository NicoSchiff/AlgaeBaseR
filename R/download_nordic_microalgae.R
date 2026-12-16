#' Download the Nordic Microalgae checklist
#'
#' Downloads the Nordic Microalgae checklist published by the Swedish
#' Meteorological and Hydrological Institute (SMHI) and reads it into a data
#' frame.
#'
#' @param save_dir Directory where the file is saved when `write = TRUE`
#'   (default: a temporary directory).
#' @param write If `TRUE`, also save the raw file to `save_dir` (default `FALSE`).
#' @param url URL of the checklist. The default points to the 2024-04-04
#'   version; pass a newer URL to use another version.
#'
#' @return A data frame with the checklist (empty strings replaced by `NA`).
#' @export
#'
#' @examples
#' \dontrun{
#' nordic <- download_nordic_microalgae()
#' head(nordic)
#' }
download_nordic_microalgae <- function(save_dir = tempdir(), write = FALSE,
                                       url = nordic_microalgae_url) {
  ab_download_table(
    httr2::request(url), save_dir, write,
    file_name = basename(url), what = "Nordic Microalgae checklist"
  )
}

nordic_microalgae_url <-
  "https://data.smhi.se/oce/SLW/checklists/2024-04-04/nordicmicroalgae_checklist_2024_apr_04.txt"
