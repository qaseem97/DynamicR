# IR-driven completion: typed formals and fsda_help(), all offline.
#
# .dispatch() is mocked so nothing reaches Python or MATLAB; each test reads
# back exactly what the typed wrapper would have sent to fsda_call().

capture_dispatch = function() {
  function(name, args) list(name = name, args = args)
}

test_that("the IR ships with the package", {
  ir_names = get(".ir_names", envir = asNamespace("Rfsda"))()
  expect_gt(length(ir_names), 0L)
  expect_true(all(c("tclust", "FSR", "tkmeans") %in% ir_names))
})

test_that("a routine in the IR gets its real arguments as formals", {
  args = names(formals(fsda$tclust))
  expect_equal(args[1:5], c("Y", "k", "alpha", "restrfactor", "..."))
  expect_true(all(c("nsamp", "plots", "restrtype", "nargout") %in% args))
})

test_that("a routine outside the IR keeps the plain callable", {
  expect_equal(names(formals(fsda$aRoutineNobodyHasWrittenYet)), "...")
})

test_that("completion offers every IR routine", {
  suggested = utils::.DollarNames(fsda, "")
  expect_true(all(c("tkmeans", "corrNominal", "MixSim") %in% suggested))
  expect_true(all(startsWith(utils::.DollarNames(fsda, "^tcl"), "tcl")))
})

test_that("typed call sends positionals in order and options by name", {
  local_mocked_bindings(.dispatch = capture_dispatch(), .package = "Rfsda")
  Y = matrix(1:6, 3)

  sent = fsda$tclust(Y, 3, nsamp = 100, plots = 0)
  expect_equal(sent$name, "tclust")
  expect_identical(sent$args[[1]], Y)
  expect_equal(sent$args[[2]], 3)
  expect_named(sent$args, c("", "", "nsamp", "plots", "nargout"))
  expect_equal(sent$args$nsamp, 100)
})

test_that("arguments the caller leaves out are never sent", {
  local_mocked_bindings(.dispatch = capture_dispatch(), .package = "Rfsda")
  sent = fsda$tclust(matrix(1:6, 3), 3)
  expect_length(sent$args, 3L)               # Y, k, nargout
  expect_false("alpha" %in% names(sent$args))
})

test_that("positionals named out of order are sent in MATLAB order", {
  local_mocked_bindings(.dispatch = capture_dispatch(), .package = "Rfsda")
  sent = fsda$tclust(k = 3, Y = "the-data")
  expect_equal(sent$args[[1]], "the-data")
  expect_equal(sent$args[[2]], 3)
})

test_that("skipping a positional is refused, not silently shifted", {
  local_mocked_bindings(.dispatch = capture_dispatch(), .package = "Rfsda")
  expect_error(fsda$tclust(matrix(1:6, 3), restrfactor = 12),
               "positional argument 'k' is missing")
})

test_that("options missing from the IR still pass through", {
  local_mocked_bindings(.dispatch = capture_dispatch(), .package = "Rfsda")
  sent = fsda$tclust(matrix(1:6, 3), 3, brandNewOption = TRUE)
  expect_true(isTRUE(sent$args$brandNewOption))
})

test_that("nargout is forwarded", {
  local_mocked_bindings(.dispatch = capture_dispatch(), .package = "Rfsda")
  sent = fsda$tclust(matrix(1:6, 3), 3, nargout = 2)
  expect_equal(sent$args$nargout, 2)
})

test_that("an explicit engine handle may still lead the arguments", {
  local_mocked_bindings(.dispatch = capture_dispatch(), .package = "Rfsda")
  fake = structure(list(module = 1, engine = 1), class = "fsda_engine")
  sent = fsda$tclust(fake, matrix(1:6, 3), 3)
  # .dispatch() hands this list to .facade_handle(), which strips the handle.
  expect_s3_class(sent$args[[1]], "fsda_engine")
  expect_length(sent$args, 4L)
})

test_that("printing a typed routine lists its arguments", {
  expect_output(print(fsda$tclust), "Arguments: Y, k, alpha")
  expect_output(print(fsda$aRoutineNobodyHasWrittenYet),
                "See the FSDA documentation")
})

# Help topics of the package. An installed package has a help index, so ask
# help(). Under pkgload (test_local, devtools::test) the package is loaded from
# its source folder, which has man/ but no help index, so read the alias
# lines of the Rd files instead.
help_topics = function(names) {
  man = system.file("man", package = "Rfsda")
  if (nzchar(man) && dir.exists(man)) {
    rd = unlist(lapply(list.files(man, "[.]Rd$", full.names = TRUE), readLines,
                       warn = FALSE, encoding = "UTF-8"))
    lines = trimws(rd[startsWith(rd, "\\alias{")])
    aliases = substr(lines, nchar("\\alias{") + 1L, nchar(lines) - 1L)
    return(names %in% aliases)
  }
  vapply(names, function(n) length(utils::help(n, package = "Rfsda")) > 0L,
         logical(1))
}

test_that("every IR routine has a help page, without exporting the routine", {
  ir_names = get(".ir_names", envir = asNamespace("Rfsda"))()
  has_page = help_topics(ir_names)
  expect_true(all(has_page), info = paste(ir_names[!has_page], collapse = ", "))
  expect_false(any(ir_names %in% getNamespaceExports("Rfsda")))
})

test_that("fsda_help explains a routine from the IR", {
  expect_output(fsda_help("tclust"), "Global trimming level")
  expect_output(fsda_help("tclust"), "rosa.unipr.it/FSDA/tclust.html")
  expect_output(fsda_help("mahalFS"), "No metadata")
  capture.output(missing_spec <- fsda_help("mahalFS"))
  expect_null(missing_spec)
})
