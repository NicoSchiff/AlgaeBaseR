# AlgaeBaseR 0.3.0

## New functions

* `AlgaeBase_search()` searches species or genera on any API field, with the
  API comparison operators (`[eq]`, `[cn]`, `[bw]`, `[rn]`, `[in]`...). A
  vector of values is sent as `[in]`.
* `AlgaeBase_genus_species()` lists every species of a genus, with filters on
  the taxonomic status (`accepted_only`) and the habitat (`marine`,
  `freshwater`, `brackish`, `terrestrial`).
* `AlgaeBase_synonyms()` returns the accepted name and all the synonyms of a
  species, from its ID or its name.

## Bug fixes

* All searches now follow the API pages. The API returns at most 50 records
  per request, so large `count` values used to return only the first 50
  records, without warning.
* `count` now defaults to `Inf` (all records) in `AlgaeBase_records_species()`
  and `AlgaeBase_records_creator()`, and `offset` is the index of the first
  record returned.
* Query field names no longer need (and drop) the deprecated `dwc:` /
  `dcterms:` prefixes.

## Documentation

* The README now matches the package (it was left out of 0.2.0).

# AlgaeBaseR 0.2.0

* AlgaeBaseR is now an installable package with `DESCRIPTION`, `NAMESPACE`,
  help pages, tests and a GitHub Actions check. `load_packages.R` is removed.
* Requests go through one shared `httr2` helper with retries and throttling.
* New: `download_dyntaxa_biota()`, `correct_scientific_names_with_dyntaxa()`,
  `correct_scientific_names_with_nordic()`.
* Fixed: `AlgaeBase_records_species()` failing when every name is found;
  `AlgaeBase_name2id()` / `AlgaeBase_records_IDs()` failing on several
  results; duplicated rows after the genus join; `correct_scientific_names*()`
  returning the first instead of the closest name; the broken Dyntaxa URL;
  `download_habs_taxlist()` failing with `RankName = FALSE`.
