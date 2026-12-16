#' Download the Dyntaxa "Biota" name list
#'
#' Downloads `dyntaxa_Biota.txt` (Swedish taxonomic database Dyntaxa) and reads
#' it into a data frame.
#'
#' The file was removed from the SHARK4R repository in November 2024 (Dyntaxa
#' now needs an API key from SLU Artdatabanken). The default URL therefore
#' points to the last commit of SHARK4R that contained it, so the list is a
#' frozen snapshot. Pass another `url` to use a newer export.
#'
#' @inheritParams download_nordic_microalgae
#' @param url URL of the tab-delimited Dyntaxa file.
#'
#' @return A data frame with the columns `TaxonId`, `ScientificName`, `Auctor`
#'   and `URL` (empty strings replaced by `NA`).
#' @export
#'
#' @examples
#' \dontrun{
#' dyntaxa <- download_dyntaxa_biota()
#' head(dyntaxa)
#' }
download_dyntaxa_biota <- function(save_dir = tempdir(), write = FALSE,
                                   url = dyntaxa_biota_url) {
  ab_download_table(
    httr2::request(url), save_dir, write,
    file_name = "dyntaxa_Biota.txt", what = "Dyntaxa Biota list"
  )
}

dyntaxa_biota_url <- paste0(
  "https://raw.githubusercontent.com/sharksmhi/SHARK4R/",
  "ec05fdb62fd2bfeacc489fd1aa16dad2e12317f1/inst/extdata/dyntaxa_Biota.txt"
)
