# AlgaeBaseR

<!-- badges: start -->
[![R-CMD-check](https://github.com/NicoSchiff/AlgaeBaseR/actions/workflows/R-CMD-check.yaml/badge.svg)](https://github.com/NicoSchiff/AlgaeBaseR/actions/workflows/R-CMD-check.yaml)
<!-- badges: end -->

**AlgaeBaseR** queries the [AlgaeBase API](https://www.algaebase.org/api/)
and helps clean phytoplankton species lists: retrieve species and genus records,
search AlgaeBase on any field, list synonyms, find AlgaeBase IDs, download
reference lists (Nordic Microalgae, Dyntaxa, the IOC-UNESCO list of harmful
microalgae) and correct misspelled names.

## Installation

```r
# install.packages("remotes")
remotes::install_github("NicoSchiff/AlgaeBaseR")
library(AlgaeBaseR)
```

All dependencies are installed automatically. Install
[`worrms`](https://cran.r-project.org/package=worrms) as well if you want
`correct_scientific_names()` to query WoRMS.

## AlgaeBase API key

The AlgaeBase functions need an API key (request one from AlgaeBase). Store it
once in your `~/.Renviron` so you never have to write it in a script:

```r
usethis::edit_r_environ()
# add the line:   ALGAEBASE_API_KEY=your_key
# then restart R
```

Every function reads `ALGAEBASE_API_KEY` by default; you can also pass
`api_key = "..."` explicitly.

## Functions

| Function | What it does |
|---|---|
| `AlgaeBase_records_species()` | Species records for a vector of names, with optional higher taxonomy and fuzzy filtering |
| `AlgaeBase_records_genus()` | Genus records for a vector of genus names |
| `AlgaeBase_records_IDs()` | Species records for a vector of AlgaeBase IDs |
| `AlgaeBase_name2id()` | AlgaeBase `scientificNameID` / `acceptedNameUsageID` of genus or species names |
| `AlgaeBase_records_creator()` | Species records entered by a given creator |
| `AlgaeBase_search()` | Search species or genera on any field, with the API operators (`[cn]`, `[bw]`, `[ge]`...) |
| `AlgaeBase_genus_species()` | Every species of a genus, filtered by status and habitat |
| `AlgaeBase_synonyms()` | Accepted name and all synonyms of a species |
| `download_nordic_microalgae()` | Nordic Microalgae checklist (SMHI) |
| `download_dyntaxa_biota()` | Dyntaxa "Biota" name list (frozen snapshot, see `?download_dyntaxa_biota`) |
| `download_habs_taxlist()` | IOC-UNESCO list of harmful microalgae (WoRMS) |
| `correct_scientific_names_with_dyntaxa()` | Closest Dyntaxa name for each name |
| `correct_scientific_names_with_nordic()` | Closest Nordic Microalgae name for each name |
| `correct_scientific_names()` | Dyntaxa, then Nordic Microalgae, then WoRMS |

Each function is documented: `?AlgaeBase_records_species`.

The API returns at most 50 records per request; every function reads all the
pages for you (use `count` to stop earlier).

## Examples

### Species records

```r
species <- AlgaeBase_records_species(
  c("Phaeocystis pouchetii", "Microcystis pulverea", "Chaetoceros gelida"),
  add_taxo = TRUE,     # add kingdom ... family
  apply_filter = TRUE, # drop returned names too far from the query
  threshold = 1        # at most 1 edited character
)

# Names that are synonyms and need to be updated
subset(species, need_taxo_update, c(raw.name, scientificName, acceptedNameUsage))

# Names that AlgaeBase does not know
subset(species, status == "Not Found", raw.name)
```

Authorship and year can stay in the input names
(`"Phaeocystis pouchetii (Hariot) Lagerheim 1893"`): they are removed with the
GBIF name parser before the query.

### Genus, IDs and creator

```r
AlgaeBase_records_genus(c("Phaeocystis", "Alexandrium"))
AlgaeBase_name2id(c("Phaeocystis pouchetii", "Alexandrium"))
AlgaeBase_records_IDs(c(52715, 43614))
AlgaeBase_records_creator("M.D. Guiry", count = 100)
```

### Advanced search

```r
# Every accepted marine Chaetoceros
AlgaeBase_genus_species("Chaetoceros", accepted_only = TRUE, marine = TRUE)

# Accepted name and synonyms
AlgaeBase_synonyms(names = "Phaeocystis pouchetii")

# Any field, with operators: [eq] [ne] [cn] [nc] [bw] [ew] [lt] [gt] [le] [ge]
# ([rn] and [in] are documented by AlgaeBase but currently answer an error).
# One criterion can hold a vector: one search per value.
AlgaeBase_search(scientificNameAuthorship = "[cn]Hasle",
                 namePublishedInYear = "[ge]1960")
AlgaeBase_search(genus = "Chaetoceros", modified = "[ge]2025-01-01")
AlgaeBase_search(genus = c("Phaeocystis", "Alexandrium"), taxonomicStatus = "C")
AlgaeBase_search("genus", genus = "[bw]Pseudo")
```

### Correcting names

```r
names <- c("Thalassiothrix nitzschioides", "Apediniella spinifera", "Azadiium concinnum")

# Download the reference lists once and reuse them
dyntaxa <- download_dyntaxa_biota()
nordic  <- download_nordic_microalgae()

correct_scientific_names(names, threshold = 4.5, dyntaxa = dyntaxa, nordic = nordic)
```

The result has one column per source and the retained correction
(`corrected_ScientificName`) with its `source`.

### Reference lists

```r
habs <- download_habs_taxlist()                    # species, varieties and formae
habs_all <- download_habs_taxlist(ranks = NULL)    # every rank
nordic <- download_nordic_microalgae(write = TRUE, save_dir = "data")  # also save the file
```

## Options

- `options(AlgaeBaseR.base_url = "https://api.algaebase.org/v1.3")` changes the
  API version.
- `options(AlgaeBaseR.page_size = 50)` sets the number of records per request
  (50 is the API maximum).
- `options(AlgaeBaseR.rate = 5)` sets the maximum number of API requests per
  second (failed requests are retried 3 times).

## License

MIT
