# Optional auto-loading through the user's .Rprofile.
#
# R cannot ask anything while a package is being installed: install.packages()
# runs the install in a separate, non-interactive R process. So the question is
# asked at the first library(Rfsda) in an interactive session instead, and
# only once: the answer is stored under tools::R_user_dir(), and the question is
# also skipped when the .Rprofile already loads the package.
#
# Nothing is ever written without a "yes", either from that prompt or from an
# explicit call to fsda_autoload().

.autoload_tag  = "# added by Rfsda::fsda_autoload()"
.autoload_line = "if (interactive()) suppressMessages(library(Rfsda))"

# The file R reads at start-up: R_PROFILE_USER if set, else ~/.Rprofile.
.rprofile_path = function() {
  env = Sys.getenv("R_PROFILE_USER")
  if (nzchar(env)) path.expand(env) else path.expand(file.path("~", ".Rprofile"))
}

.read_rprofile = function(path = .rprofile_path()) {
  if (file.exists(path)) readLines(path, warn = FALSE) else character()
}

# Does the .Rprofile already load the package, by our line or the user's own?
.autoload_present = function(lines = .read_rprofile()) {
  any(grepl("(library|require)\\(\\s*[\"']?Rfsda[\"']?\\s*[,)]", lines))
}

.decision_file = function() {
  file.path(tools::R_user_dir("Rfsda", which = "config"), "autoload")
}

.remember_decision = function(answer) {
  f = .decision_file()
  dir.create(dirname(f), recursive = TRUE, showWarnings = FALSE)
  writeLines(answer, f)
}

.should_ask_autoload = function() {
  interactive() &&
    !isFALSE(getOption("Rfsda.ask_autoload")) &&
    !nzchar(Sys.getenv("_R_CHECK_PACKAGE_NAME_")) &&   # never under R CMD check
    !file.exists(.decision_file()) &&
    !.autoload_present()
}

.ask_autoload = function() {
  ans = utils::askYesNo(
    paste0("Rfsda: load it automatically in every new R session?\n",
           "This adds one line to ", .rprofile_path(), "."),
    default = FALSE)
  if (is.na(ans)) return(invisible(NULL))   # cancelled: ask again next time
  if (isTRUE(ans)) {
    fsda_autoload(TRUE)
  } else {
    .remember_decision("no")
    packageStartupMessage("Not added. Run Rfsda::fsda_autoload() any time to turn it on.")
  }
  invisible(ans)
}

.onAttach = function(libname, pkgname) {
  if (.should_ask_autoload()) {
    # Attaching must never fail because of this question.
    tryCatch(.ask_autoload(), error = function(e) {
      packageStartupMessage(conditionMessage(e))
    })
  }
}

# writeLines() with a clear error instead of a bare file() warning.
.write_rprofile = function(lines, path) {
  ok = tryCatch({
    writeLines(lines, path)
    TRUE
  }, warning = function(w) FALSE, error = function(e) FALSE)
  if (!ok) {
    stop("Rfsda could not write ", path, ". Add this line to it by hand:\n  ",
         .autoload_line, call. = FALSE)
  }
}

#' Load Rfsda automatically in every R session
#'
#' `fsda_autoload()` adds one line to your `.Rprofile` so that `Rfsda` is
#' attached in every new interactive R session (RStudio included), and `fsda$`
#' works without typing `library(Rfsda)` first. `fsda_autoload(FALSE)`
#' removes that line again.
#'
#' The first time `library(Rfsda)` runs in an interactive session, the
#' package asks once whether to do this. The answer is remembered, so the
#' question does not come back; call this function to change it later. Set
#' `options(Rfsda.ask_autoload = FALSE)` to never be asked.
#'
#' The file used is the one named by the `R_PROFILE_USER` environment variable,
#' or `~/.Rprofile` otherwise. A project's own `.Rprofile` (in the working
#' directory) takes precedence over that file when R starts, as usual in R.
#'
#' @param enable `TRUE` to add the line, `FALSE` to remove it.
#' @return The path of the `.Rprofile` file, invisibly.
#' @examples
#' \dontrun{
#' fsda_autoload()        # turn auto-loading on
#' fsda_autoload(FALSE)   # and off again
#' }
#' @export
fsda_autoload = function(enable = TRUE) {
  path  = .rprofile_path()
  lines = .read_rprofile(path)
  if (isTRUE(enable)) {
    if (.autoload_present(lines)) {
      message("Rfsda is already loaded from ", path)
    } else {
      .write_rprofile(c(lines, .autoload_tag, .autoload_line), path)
      message("Added to ", path, ".\n",
              "Restart R to take effect (RStudio: Session > Restart R).")
    }
    .remember_decision("yes")
  } else {
    ours = lines %in% c(.autoload_tag, .autoload_line)
    if (any(ours)) {
      .write_rprofile(lines[!ours], path)
      message("Removed from ", path, ".")
    } else {
      message("No line added by Rfsda in ", path, ".")
    }
    .remember_decision("no")
  }
  invisible(path)
}
