test_that("ab_query_value() formats operators and vectors", {
  expect_equal(ab_query_value("Chaetoceros"), "Chaetoceros")
  expect_equal(unclass(ab_query_value("[cn]M.D. Guiry")), "[cn]M.D.%20Guiry")
  expect_equal(unclass(ab_query_value("[BW]Pseudo")), "[bw]Pseudo")
  expect_error(ab_query_value(c("a", "b")), "one value per criterion")
  expect_equal(unclass(ab_query_value("[rn]1900, 1950")), "[rn]1900,1950")
  expect_equal(ab_query_value(TRUE), "true")
  expect_error(ab_query_value("[zz]x"), "Unknown AlgaeBase operator")
  expect_error(ab_query_value(NA), "empty or NA")
})

test_that("ab_format_query() drops the deprecated prefixes", {
  q <- ab_format_query(list(`dwc:genus` = "A", `dcterms:creator` = "[bw]B", specificEpithet = "c"))
  expect_equal(names(q), c("genus", "creator", "specificepithet"))
  expect_error(ab_format_query(list("A")), "must be named")
})

# Fake API holding `n_total` records, served by pages.
local_paged_api <- function(n_total, env = parent.frame()) {
  calls <- new.env()
  calls$n <- 0
  testthat::local_mocked_bindings(
    ab_request = function(path, api_key, query = list()) {
      calls$n <- calls$n + 1
      first <- query$offset + 1
      last <- min(query$offset + query$count, n_total)
      ids <- if (first <= last) first:last else integer()
      list(
        result = if (length(ids)) data.frame(`dwc:scientificNameID` = ids, check.names = FALSE) else list(),
        `_pagination` = list(`_total_number_of_results` = n_total)
      )
    },
    .env = env
  )
  calls
}

test_that("ab_search() reads every page", {
  calls <- local_paged_api(120)
  out <- ab_search("species", "k", list(genus = "A"))
  expect_equal(nrow(out), 120)
  expect_equal(out$scientificNameID, as.character(1:120))
  expect_equal(calls$n, 3)
})

test_that("ab_search() honours offset and count", {
  local_paged_api(120)
  out <- ab_search("species", "k", list(genus = "A"), offset = 10, count = 60)
  expect_equal(out$scientificNameID, as.character(11:70))
})

test_that("ab_search() returns NULL when nothing matches", {
  local_paged_api(0)
  expect_null(ab_search("species", "k", list(genus = "A")))
})

test_that("AlgaeBase_search() needs a criterion", {
  expect_error(AlgaeBase_search(api_key = "k"), "at least one search criterion")
  expect_error(AlgaeBase_search(genus = c("A", "B"), taxonomicStatus = c("C", "S"), api_key = "k"),
               "Only one criterion")
})

test_that("AlgaeBase_search() searches a vector value by value", {
  seen <- character()
  testthat::local_mocked_bindings(
    ab_request = function(path, api_key, query = list()) {
      seen <<- c(seen, query$genus)
      list(result = data.frame(`dwc:genus` = query$genus, check.names = FALSE))
    }
  )
  out <- AlgaeBase_search(genus = c("A", "B"), api_key = "k")
  expect_equal(out$genus, c("A", "B"))
  expect_equal(seen, c("A", "B"))
})

test_that("AlgaeBase_genus_species() filters status and habitat", {
  testthat::local_mocked_bindings(
    ab_request = function(path, api_key, query = list()) {
      list(result = data.frame(
        `dwc:genus` = c("Chaetoceros", "Chaetoceros", "Chaetoceros", "Chaetocerosx"),
        `dwc:scientificNameID` = c(1, 2, 3, 4),
        `dwc:acceptedNameUsageID` = c(1, 1, 3, 4),
        `dwc:isMarine` = c("true", "true", "false", "true"),
        check.names = FALSE
      ))
    }
  )
  all <- AlgaeBase_genus_species("Chaetoceros", api_key = "k")
  expect_equal(all$scientificNameID, 1:3)
  expect_equal(all$is_accepted, c(TRUE, FALSE, TRUE))
  acc <- AlgaeBase_genus_species("Chaetoceros", accepted_only = TRUE, api_key = "k")
  expect_equal(acc$scientificNameID, c(1, 3))
  mar <- AlgaeBase_genus_species("Chaetoceros", accepted_only = TRUE, marine = TRUE, api_key = "k")
  expect_equal(mar$scientificNameID, 1)
})

test_that("AlgaeBase_synonyms() follows the accepted name", {
  testthat::local_mocked_bindings(
    ab_request = function(path, api_key, query = list()) {
      if (path == "species/2") {
        return(list(details = list(`dwc:scientificNameID` = 2, `dwc:acceptedNameUsageID` = 1,
                                   `dwc:genus` = "Oldgenus", `dwc:specificEpithet` = "alba")))
      }
      if (path == "species/1") {
        return(list(details = list(`dwc:scientificNameID` = 1, `dwc:acceptedNameUsageID` = 1,
                                   `dwc:genus` = "Newgenus", `dwc:specificEpithet` = "alba")))
      }
      # Candidates: 5 is a synonym of 1, 9 is unrelated
      list(result = data.frame(`dwc:scientificNameID` = c(1, 2, 5, 9),
                               `dwc:acceptedNameUsageID` = c(1, 1, 1, 9), check.names = FALSE))
    }
  )
  out <- AlgaeBase_synonyms(ids = 2, api_key = "k")
  expect_equal(sort(out$scientificNameID), c(1, 2, 5))
  expect_equal(out$is_accepted[out$scientificNameID == 1], TRUE)
  expect_equal(unique(out$accepted_ID), 1)
  expect_error(AlgaeBase_synonyms(api_key = "k"), "Give `ids` or `names`")
})

test_that("names without acceptedNameUsageID are not accepted", {
  testthat::local_mocked_bindings(
    ab_request = function(path, api_key, query = list()) {
      list(result = data.frame(`dwc:genus` = "A", `dwc:scientificNameID` = c(1, 2),
                               `dwc:acceptedNameUsageID` = c(1, NA), check.names = FALSE))
    }
  )
  out <- AlgaeBase_genus_species("A", api_key = "k")
  expect_equal(out$is_accepted, c(TRUE, FALSE))
  expect_equal(nrow(AlgaeBase_genus_species("A", accepted_only = TRUE, api_key = "k")), 1)
})
