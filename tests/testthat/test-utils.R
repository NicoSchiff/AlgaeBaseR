test_that("ab_api_key() refuses a missing key", {
  expect_error(ab_api_key(""), "API key is required")
  expect_error(ab_api_key(NA_character_), "API key is required")
  expect_equal(ab_api_key("abc"), "abc")
})

test_that("ab_clean_cols() removes the API prefixes", {
  df <- tibble::tibble(`dwc:genus` = "a", `dcterms:modified` = "b",
                       `details.dwc:scientificName` = "c", `classification.dwc:taxonRank1` = "d")
  expect_equal(names(ab_clean_cols(df)), c("genus", "modified", "scientificName", "taxonRank1"))
})

test_that("ab_as_chr_tibble() flattens list columns", {
  df <- data.frame(a = 1:2)
  df$b <- list(c("x", "y"), NULL)
  out <- ab_as_chr_tibble(df)
  expect_equal(out$a, c("1", "2"))
  expect_equal(out$b, c("x; y", NA))
})

test_that("ab_build_name() adds the infraspecific rank", {
  expect_equal(
    ab_build_name(c("Ceratium", "Ceratium", NA, "Ceratium"),
                  c("tripos", "tripos", NA, NA),
                  forma = c(NA, NA, NA, NA),
                  subspecies = c(NA, NA, NA, NA),
                  variety = c(NA, "atlanticum", NA, NA)),
    c("Ceratium tripos", "Ceratium tripos var. atlanticum", NA, "Ceratium")
  )
})

test_that("ab_closest_match() returns the closest name, not the first one", {
  ref <- c("Chaetoceros gelidus", "Chaetoceros gelida")
  expect_equal(ab_closest_match("Chaetoceros gelida", ref, 3), "Chaetoceros gelida")
  expect_equal(ab_closest_match("Chaetoceros gelidaa", ref, 3), "Chaetoceros gelida")
  expect_equal(ab_closest_match("Something else", ref, 2), NA_character_)
})

test_that("ab_is_similar() keeps NA rows", {
  expect_equal(ab_is_similar(c("abc", "abd", NA), c("abc", "xyz", "abc"), 1), c(TRUE, FALSE, TRUE))
})

test_that("ab_blank_to_na() only touches character columns", {
  df <- data.frame(a = c("", "x"), b = 1:2, stringsAsFactors = FALSE)
  out <- ab_blank_to_na(df)
  expect_equal(out$a, c(NA, "x"))
  expect_equal(out$b, 1:2)
})

test_that("ab_strip_authorship() keeps the name and drops the authority", {
  expect_equal(
    ab_strip_authorship(c("Phaeocystis pouchetii (Hariot) Lagerheim", "Ceratium tripos var. atlanticum Ostenfeld",
                          "Phaeocystis Lagerheim, 1893", "Chaetoceros")),
    c("Phaeocystis pouchetii", "Ceratium tripos var. atlanticum", "Phaeocystis", "Chaetoceros")
  )
})
