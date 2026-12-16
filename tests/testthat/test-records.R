# These tests replace the API by fake answers, so they run offline and
# without an API key.

fake_species <- function(name, accepted_id = "2") {
  list(result = data.frame(
    `dwc:scientificName` = paste(name, "Author 1900"),
    `dwc:acceptedNameUsage` = paste(name, "Author 1900"),
    `dwc:scientificNameID` = 1L, `dwc:acceptedNameUsageID` = accepted_id,
    `dwc:genus` = strsplit(name, " ")[[1]][1],
    `dwc:specificEpithet` = strsplit(name, " ")[[1]][2],
    `dwc:taxonRank` = "species",
    check.names = FALSE
  ))
}

fake_genus <- function(genus) {
  list(result = data.frame(`dwc:genus` = genus, `dwc:kingdom` = "Chromista",
                           `dwc:phylum` = "Haptophyta", `dwc:class` = "C",
                           `dwc:order` = "O", `dwc:family` = "F", check.names = FALSE))
}

local_fake_api <- function(env = parent.frame()) {
  testthat::local_mocked_bindings(
    ab_canonical = function(x) trimws(sub(" [A-Z][a-z]+ [0-9]{4}$", "", x)),
    ab_request = function(path, api_key, query = list()) {
      q <- query$scientificname
      if (path == "genus") return(fake_genus(q))
      if (q == "Unknownus nowhere") return(list(result = list()))
      if (q == "Many results") {
        out <- rbind(fake_species("Many results")$result, fake_species("Many resultz")$result,
                     fake_species("Totally different")$result)
        return(list(result = out))
      }
      fake_species(q)
    },
    .env = env
  )
}

test_that("AlgaeBase_records_species() works when every name is found", {
  local_fake_api()
  out <- AlgaeBase_records_species(c("Phaeocystis pouchetii", "Alexandrium minutum"), api_key = "k")
  expect_equal(nrow(out), 2)
  expect_equal(out$status, c("Found", "Found"))
  expect_equal(out$scientificName, c("Phaeocystis pouchetii", "Alexandrium minutum"))
  expect_equal(out$kingdom, c("Chromista", "Chromista"))
  expect_true(all(out$need_taxo_update))
  expect_equal(out$acceptedNameUsageAuthorship, c("Author 1900", "Author 1900"))
})

test_that("AlgaeBase_records_species() keeps a row for names not found", {
  local_fake_api()
  out <- suppressMessages(
    AlgaeBase_records_species(c("Phaeocystis pouchetii", "Unknownus nowhere"), api_key = "k")
  )
  expect_equal(out$status, c("Found", "Not Found"))
  expect_equal(out$raw.name[2], "Unknownus nowhere")
})

test_that("AlgaeBase_records_species() filters distant names", {
  local_fake_api()
  out <- AlgaeBase_records_species("Many results", api_key = "k", add_taxo = FALSE)
  expect_equal(out$scientificName, c("Many results", "Many resultz"))
  out0 <- AlgaeBase_records_species("Many results", api_key = "k", add_taxo = FALSE, threshold = 0)
  expect_equal(out0$scientificName, "Many results")
  all <- AlgaeBase_records_species("Many results", api_key = "k", add_taxo = FALSE, apply_filter = FALSE)
  expect_equal(nrow(all), 3)
})

test_that("AlgaeBase_name2id() handles several results per name", {
  local_fake_api()
  out <- suppressMessages(
    AlgaeBase_name2id(c("Many results", "Unknownus nowhere", "Phaeocystis"), api_key = "k")
  )
  expect_equal(out$raw_name, c("Many results", "Many results", "Unknownus nowhere", "Phaeocystis"))
  expect_true(is.na(out$scientificNameID[3]))
})

test_that("functions refuse to run without an API key", {
  withr_key <- Sys.getenv("ALGAEBASE_API_KEY")
  on.exit(Sys.setenv(ALGAEBASE_API_KEY = withr_key))
  Sys.setenv(ALGAEBASE_API_KEY = "")
  expect_error(AlgaeBase_records_species("Phaeocystis pouchetii"), "API key")
  expect_error(AlgaeBase_records_genus("Phaeocystis"), "API key")
})
