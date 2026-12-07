# Routine metadata from the codegen IR -- completion and help ONLY.
#
# `.fsda_ir` lives in R/sysdata.rda, built from IntRep.json by
# data-raw/build_ir.R. It never decides what can be called: `fsda$<name>`
# still accepts every name, and a routine missing from the IR simply gets the
# plain `function(...)` callable it always had.

.ir_table = function() {
  ns = asNamespace("Rfsda")
  if (exists(".fsda_ir", envir = ns, inherits = FALSE)) {
    get(".fsda_ir", envir = ns)
  } else {
    list()
  }
}

.ir_spec = function(name) {
  .ir_table()[[name]]
}

.ir_names = function() {
  names(.ir_table())
}

# MATLAB positional slots, in order. `required`, `ordered` and `positional`
# all travel by position; `namevalue` and `properties` travel as name/value.
.positional_kinds = c("required", "ordered", "positional")

.ir_split = function(spec) {
  nms = vapply(spec$inputs, `[[`, "", "name")
  kinds = vapply(spec$inputs, `[[`, "", "kind")
  is_pos = kinds %in% .positional_kinds
  list(positional = nms[is_pos], namevalue = nms[!is_pos])
}

# function(Y, k, alpha, ..., nsamp, plots, nargout = 1)
#
# No defaults are invented: an argument the caller leaves out is never sent,
# so MATLAB applies its own default exactly as it would without the bridge.
.ir_formals = function(spec) {
  parts = .ir_split(spec)
  empty = function(n) stats::setNames(rep(list(quote(expr = )), length(n)), n)
  c(empty(parts$positional), alist(... = ), empty(parts$namevalue),
    alist(nargout = 1))
}

# Turn the arguments a typed wrapper actually received back into the plain
# (positional, named) form fsda_call() takes. `supplied` is the set of formal
# names the caller passed; `values` holds their evaluated values.
.ir_collect = function(spec, supplied, values, dots) {
  parts = .ir_split(spec)
  pos_given = parts$positional %in% supplied

  # MATLAB has no named positionals: skipping one would shift every later
  # argument into the wrong slot without any error, so refuse it here.
  if (any(pos_given)) {
    last = max(which(pos_given))
    gap = parts$positional[seq_len(last)][!pos_given[seq_len(last)]]
    if (length(gap) > 0L) {
      stop(spec$name, ": positional argument '", gap[[1L]], "' is missing ",
           "but a later one was given. MATLAB arguments are positional, so ",
           "pass every argument before the last one you use.", call. = FALSE)
    }
  }

  dot_names = names(dots)
  if (is.null(dot_names)) dot_names = rep("", length(dots))

  positional = c(values[parts$positional[pos_given]], dots[dot_names == ""])
  named = c(values[intersect(parts$namevalue, supplied)], dots[dot_names != ""])
  list(positional = unname(positional), named = named)
}

#' Show what the bridge knows about an FSDA routine
#'
#' Prints the routine's arguments and their descriptions, taken from FSDA's own
#' `functionSignatures.json` and `.m` documentation through the codegen IR.
#' Routines outside the IR still work through [fsda]; they just have no
#' metadata here.
#'
#' @param name Name of the FSDA routine, e.g. `"tclust"`.
#' @return Invisibly, the routine's metadata as a list, or `NULL` if the IR
#'   has no entry for it.
#' @examples
#' fsda_help("tclust")
#' @export
fsda_help = function(name) {
  spec = .ir_spec(name)
  if (is.null(spec)) {
    cat("No metadata for '", name, "'. It may still work as fsda$", name,
        "(...);\nsee https://rosa.unipr.it/FSDA/", name, ".html\n", sep = "")
    return(invisible(NULL))
  }

  parts = .ir_split(spec)
  cat(spec$name, ": ", spec$description, "\n", sep = "")
  cat("Category: ", spec$category, "\n\n", sep = "")
  cat("Usage:\n  fsda$", spec$name, "(",
      paste(c(parts$positional, if (length(parts$namevalue)) "<name> = <value>"),
            collapse = ", "),
      ")\n", sep = "")

  show = function(title, nms) {
    if (length(nms) == 0L) return(invisible())
    cat("\n", title, ":\n", sep = "")
    for (p in spec$inputs[vapply(spec$inputs, `[[`, "", "name") %in% nms]) {
      cat(sprintf("  %-22s %s", p$name, p$purpose))
      if (!is.na(p$type)) cat(" [", p$type, "]", sep = "")
      cat("\n")
    }
  }
  show("Positional arguments", parts$positional)
  show("Name/value options", parts$namevalue)

  if (length(spec$outputs)) {
    cat("\nOutputs: ", paste(spec$outputs, collapse = ", "), "\n", sep = "")
  }
  cat("Docs: ", spec$url, "  (help page: ?", spec$name, ")\n", sep = "")
  invisible(spec)
}
