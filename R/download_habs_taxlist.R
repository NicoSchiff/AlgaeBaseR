#' Download the IOC-UNESCO list of harmful microalgae (HABs)
#'
#' Downloads the taxonomic list of the IOC-UNESCO Taxonomic Reference List of
#' Harmful Micro Algae, hosted by WoRMS, and reads it into a data frame. Each
#' logical argument adds or removes a column of the export.
#'
#' @inheritParams download_nordic_microalgae
#' @param ranks Taxon ranks to keep (default species, varieties and formae).
#'   `NULL` keeps every rank. Ignored when `RankName = FALSE`.
#' @param output_type Format of the export (default `"txt"`).
#' @param p,what Export parameters of the WoRMS form (defaults `"download"` and
#'   `"taxlist"`).
#' @param id Include AphiaID.
#' @param dn Include ScientificName.
#' @param auth Include Authority.
#' @param tu_fossil Include fossil status.
#' @param RankName Include taxonRank.
#' @param status_name Include taxonomicStatus.
#' @param qualitystatus_name Include quality status.
#' @param modified Include DateLastModified.
#' @param lsid Include LSID (Life Science Identifier).
#' @param tu_parent Include parent AphiaID.
#' @param tu_sp Include stored path.
#' @param citation Include citation.
#' @param Classification Include classification (kingdom, phylum, class...).
#' @param Environment Include environment (marine, brackish, fresh, terrestrial).
#' @param Accepted_taxon Include the accepted taxon (name, authority, AphiaID).
#'
#' @return A data frame with the HABs list (empty strings replaced by `NA`).
#' @export
#'
#' @examples
#' \dontrun{
#' habs <- download_habs_taxlist()
#' head(habs)
#' }
download_habs_taxlist <- function(save_dir = tempdir(), write = FALSE,
                                  ranks = c("Species", "Variety", "Forma"),
                                  output_type = "txt", p = "download", what = "taxlist",
                                  id = TRUE, dn = TRUE, auth = TRUE, tu_fossil = TRUE,
                                  RankName = TRUE, status_name = TRUE, qualitystatus_name = TRUE,
                                  modified = TRUE, lsid = TRUE, tu_parent = TRUE, tu_sp = TRUE,
                                  citation = TRUE, Classification = TRUE, Environment = TRUE,
                                  Accepted_taxon = TRUE) {
  flags <- list(
    id = id, dn = dn, auth = auth, tu_fossil = tu_fossil, RankName = RankName,
    status_name = status_name, qualitystatus_name = qualitystatus_name,
    modified = modified, lsid = lsid, tu_parent = tu_parent, tu_sp = tu_sp,
    citation = citation, Classification = Classification,
    Environment = Environment, Accepted_taxon = Accepted_taxon
  )
  form <- c(
    list(output_type = output_type, submitted = "1", p = p, what = what),
    lapply(flags, function(f) if (isTRUE(f)) "1" else "0")
  )

  req <- httr2::request("https://www.marinespecies.org/hab/aphia.php?p=export&what=taxlist")
  req <- httr2::req_body_form(req, !!!form)
  habs <- ab_download_table(req, save_dir, write, file_name = "HABs_taxlist.txt",
                            what = "HABs taxonomic list")

  if (!is.null(ranks) && "taxonRank" %in% names(habs)) {
    habs <- habs[habs$taxonRank %in% ranks, , drop = FALSE]
    rownames(habs) <- NULL
  }
  habs
}
