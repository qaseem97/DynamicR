# fsda_autoload() and the one-time question. Everything is pointed at temporary
# files, so the real ~/.Rprofile and config directory are never touched.

# Points R_PROFILE_USER and R_USER_CONFIG_DIR at temp paths; returns a function
# that puts everything back, for on.exit().
autoload_sandbox = function() {
  rprof = tempfile(fileext = ".Rprofile")
  cfg   = tempfile("cfg")
  old = Sys.getenv(c("R_PROFILE_USER", "R_USER_CONFIG_DIR"), unset = NA)
  Sys.setenv(R_PROFILE_USER = rprof, R_USER_CONFIG_DIR = cfg)
  list(rprof = rprof, restore = function() {
    for (n in names(old)) {
      if (is.na(old[[n]])) Sys.unsetenv(n) else do.call(Sys.setenv, as.list(old[n]))
    }
    unlink(c(rprof, cfg), recursive = TRUE)
  })
}

test_that("fsda_autoload() adds the line once and removes only its own lines", {
  sb = autoload_sandbox(); on.exit(sb$restore())
  rprof = sb$rprof
  writeLines("options(digits = 4)", rprof)

  expect_message(fsda_autoload(), "Added")
  expect_message(fsda_autoload(), "already")          # idempotent
  lines = readLines(rprof)
  expect_equal(sum(lines == Rfsda:::.autoload_line), 1L)
  expect_true(Rfsda:::.autoload_present(lines))
  expect_equal(readLines(Rfsda:::.decision_file()), "yes")

  expect_message(fsda_autoload(FALSE), "Removed")
  expect_equal(readLines(rprof), "options(digits = 4)")  # user's line kept
  expect_equal(readLines(Rfsda:::.decision_file()), "no")
})

test_that("a .Rprofile that already loads the package counts as present", {
  expect_true(Rfsda:::.autoload_present("library(Rfsda)"))
  expect_true(Rfsda:::.autoload_present("require('Rfsda', quietly = TRUE)"))
  expect_false(Rfsda:::.autoload_present("library(RfsdaX)"))
  expect_false(Rfsda:::.autoload_present(character()))
})

test_that("no question outside an interactive session", {
  sb = autoload_sandbox(); on.exit(sb$restore())
  expect_false(Rfsda:::.should_ask_autoload())
})

test_that("an unwritable .Rprofile gives a clear error and stores no answer", {
  sb = autoload_sandbox(); on.exit(sb$restore())
  Sys.setenv(R_PROFILE_USER = file.path(tempfile("nodir"), "x.Rprofile"))
  expect_error(fsda_autoload(), "could not write")
  expect_false(file.exists(Rfsda:::.decision_file()))   # asked again later
})
