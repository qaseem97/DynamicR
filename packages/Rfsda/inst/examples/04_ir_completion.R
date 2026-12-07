# IR-driven completion on the dynamic facade. Runs WITHOUT MATLAB.
#
#   Rscript inst/examples/04_ir_completion.R
#
# Nothing here calls a routine; it shows what the editor and the user see.

library(Rfsda)

cat("== 1. Routine names offered after `fsda$tc` ==\n")
print(utils::.DollarNames(fsda, "^tc"))

cat("\n== 2. A routine the IR knows: real arguments ==\n")
print(args(fsda$tclust))

cat("\n== 3. A routine the IR does not know: still callable ==\n")
print(args(fsda$mahalFS))

cat("\n== 4. Printing a routine ==\n")
print(fsda$tclust)

cat("\n== 5. Help from the IR ==\n")
fsda_help("tkmeans")

cat("\n== 6. Skipping a positional argument is caught in R ==\n")
tryCatch(fsda$tclust(matrix(rnorm(20), 10), restrfactor = 12),
         error = function(e) cat("Error:", conditionMessage(e), "\n"))
