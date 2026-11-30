# Rebuilds the 14 households of the 2021 PDM that do-file 12 dropped as duplicates, for do-file 34
# (issue "Households with a repeated ID dropped"). Decision of 30 November 2026: restore them.
#
# The 2021 PDM ID is CONCAT(village, enumerator, household number, department). The raw file gives 13 IDs to two
# households (three for one ID): different heads (sex, age) and sizes, in the same department. Do-file 12 kept the
# first row of each ("duplicates drop ID, force"), and the steps after it do the same.
#
# The module files of Rmds 01 to 34 still hold all 27 rows, in the raw file's order. This script:
#   1. copies the raw files, the module files and the data the merge steps read into a work folder, and gives the k-th
#      row of a repeated ID (k >= 2) the ID "<ID>_k" in the raw file and in every module file. The ABI module keeps one
#      row for 8 of these IDs, whose rows have the same ABI answers: it is copied for the other IDs;
#   2. reruns the merge, do-files 12 to 33 with the R scripts of steps 23, 24, 25 and 29 and the cost scripts, in that
#      folder. Three changes to the copies: do-file 14 gets its corrected rCSI module in the file, as Stata batch mode
#      drops the argument; do-file 15 is skipped, as do-file 12 now applies its fix (its output is used as v2); do-file
#      33 accepts more phase changes, as some restored households change phase too;
#   3. stops unless the rerun gives the 17,255 households of the merged file identical, column by column, with the
#      same labels;
#   4. writes the 14 restored households, with every column of the merged file, to WFP_Chad_restored_households.dta in
#      the module folder.
# The original files are read, not changed. Runs from the repository root; needs Stata (STATA_EXE) and R.

suppressMessages({ library(haven); library(readxl) })
DIR_INPUT <- Sys.getenv("WFP_INPUT_DIR", "C:/Users/AHema/OneDrive - CGIAR/Desktop/WFP Resilience dataset/data/input_data/Chad")
DIR_MODULES <- Sys.getenv("WFP_MODULES_DIR", "C:/Users/AHema/OneDrive - CGIAR/Desktop/WFP Resilience dataset/data/output_data/Chad")
DIR_MERGED <- Sys.getenv("WFP_MERGED_DIR", "C:/Users/AHema/OneDrive - CGIAR/Desktop/2024/WFP/CBA - Chad/data")
STATA <- Sys.getenv("STATA_EXE", "C:/Program Files/StataNow19/StataMP-64.exe")
MERGED <- "WFP_Chad_2018-2023_20261130_v18.dta"
WORK <- Sys.getenv("WFP_RERUN_DIR", file.path(tempdir(), "wfp_rerun"))
if (!file.exists("merge/12_WFP_Chad_CBA_data_preparation.do")) stop("Run this script from the repository's root.", call. = FALSE)
if (!file.exists(STATA)) stop("Stata not found: set STATA_EXE.", call. = FALSE)
if (dir.exists(WORK)) unlink(WORK, recursive = TRUE)
for (d in c("input", "modules", "data/pipeline_fixes", "data/cost data", "data/cost data clean", "do")) dir.create(file.path(WORK, d), recursive = TRUE)
win <- function(p) gsub("/", "\\\\", normalizePath(p, winslash = "/", mustWork = FALSE))
cp <- function(from, to) stopifnot(file.copy(from, to, overwrite = TRUE))

# ---- 1. Work copies with unique IDs -------------------------------------------------------------------------------
cat("Copying the inputs to", WORK, "\n")
for (f in list.files(DIR_INPUT, pattern = "[.](sav|xlsx)$", full.names = TRUE)) cp(f, file.path(WORK, "input"))
for (f in list.files(DIR_MODULES, pattern = "[.]dta$", full.names = TRUE)) cp(f, file.path(WORK, "modules"))
cp(file.path(DIR_MERGED, "cadre_harmonise_caf_ipc_mar24_final_ver-2.xlsx"), file.path(WORK, "data"))
cp(file.path(DIR_MERGED, "pipeline_fixes", "WFP_Chad_rCSI_rCSIBorrow_fixed.dta"), file.path(WORK, "data", "pipeline_fixes"))
for (d in c("cost data", "cost data clean")) for (f in list.files(file.path(DIR_MERGED, d), full.names = TRUE)) cp(f, file.path(WORK, "data", d))

hv <- as.data.frame(read_excel(file.path(DIR_INPUT, "Chad_Harmonization.xlsx"), "variables_harmonization"))
de <- as.data.frame(read_excel(file.path(DIR_INPUT, "Chad_Harmonization.xlsx"), "description"))
raw_file <- de$Data[de$Name == "Chad_pdm_2021"]; id_col <- hv[hv$NewVariable_Name == "ID", "Chad_pdm_2021"]
r <- read_sav(file.path(DIR_INPUT, raw_file))
ids <- as.character(zap_labels(r[[id_col]]))
dup <- unique(ids[duplicated(ids)])
occ <- ave(seq_along(ids), ids, FUN = seq_along)
new_ids <- ifelse(ids %in% dup & occ > 1, paste0(ids, "_", occ), ids)
restored <- new_ids[new_ids != ids]
stopifnot(length(dup) == 13, length(restored) == 14, !anyDuplicated(new_ids))
lab <- attr(r[[id_col]], "label"); r[[id_col]] <- structure(new_ids, label = lab)
write_sav(r, file.path(WORK, "input", raw_file))

# A file built from the merged file (17,255 rows) has none of the extra rows: it is rebuilt by the rerun, not renamed.
rename_module <- function(p) {
  m <- read_dta(p); if (!"ID" %in% names(m)) return(0)
  mi <- as.character(m$ID); k <- which(mi %in% dup); if (!length(k)) return(0)
  if (nrow(m) == 17255) return(0)
  add <- list()
  for (id in unique(mi[k])) {
    rows <- which(mi == id); want <- new_ids[ids == id]
    if (length(rows) == length(want)) m$ID[rows] <- want
    else if (length(rows) == 1) { e <- m[rep(rows, length(want) - 1), ]; e$ID <- want[-1]; add[[length(add) + 1]] <- e }
    else stop(basename(p), ": ", length(rows), " rows for an ID with ", length(want), " raw rows", call. = FALSE)
  }
  if (length(add)) m <- rbind(m, do.call(rbind, add))
  write_dta(m, p); 1
}
mods <- c(list.files(file.path(WORK, "modules"), pattern = "^(WFP_Chad_|Chad_pdm_2021_assistance).*[.]dta$", full.names = TRUE),
          file.path(WORK, "data", "pipeline_fixes", "WFP_Chad_rCSI_rCSIBorrow_fixed.dta"))
cat("Module files with the new IDs:", sum(vapply(mods, rename_module, 0)), "\n")

# ---- 2. Rerun the merge in the work folder -------------------------------------------------------------------------
REAL <- c(gsub("/", "\\\\", DIR_MODULES), gsub("/", "\\\\", DIR_INPUT), gsub("/", "\\\\", DIR_MERGED))
WORKW <- c(win(file.path(WORK, "modules")), win(file.path(WORK, "input")), win(file.path(WORK, "data")))
dofile <- function(n) {
  f <- list.files("merge", pattern = sprintf("^%02d_.*[.]do$", n), full.names = TRUE)
  s <- readLines(f, warn = FALSE, encoding = "UTF-8")
  for (i in seq_along(REAL)) s <- gsub(REAL[i], WORKW[i], s, fixed = TRUE)
  if (n == 14) { i <- which(s == "args module_fixed"); stopifnot(length(i) == 1)
    s[i] <- paste0('local module_fixed "', win(file.path(WORK, "data", "pipeline_fixes", "WFP_Chad_rCSI_rCSIBorrow_fixed.dta")), '"') }
  if (n == 33) { i <- which(s == "assert r(N) == 8993"); stopifnot(length(i) == 1); s[i] <- "assert r(N) >= 8993" }
  if (any(grepl("WFP Resilience dataset|CBA - Chad\\\\data", s))) stop("do-file ", n, ": a real path is left", call. = FALSE)
  out <- file.path(WORK, "do", sprintf("d%02d.do", n)); writeLines(s, out, useBytes = TRUE); out
}
run_do <- function(n) {
  f <- dofile(n); log <- sub("[.]do$", ".log", f)
  old <- setwd(dirname(f)); on.exit(setwd(old))
  system2(STATA, c("/e", "do", basename(f)), wait = TRUE)
  l <- readLines(log, warn = FALSE)
  e <- grep("^r\\([0-9]+\\);", l)
  if (length(e)) stop("do-file ", n, " failed:\n", paste(l[max(1, e[1] - 15):e[1]], collapse = "\n"), call. = FALSE)
  cat("  do-file", n, "done\n")
}
run_r <- function(script) {
  # system2's env argument does not work on Windows: set the variables for the child process, then restore them.
  vars <- c(WFP_INPUT_DIR = file.path(WORK, "input"), WFP_MODULES_DIR = file.path(WORK, "modules"), WFP_MERGED_DIR = file.path(WORK, "data"))
  old <- Sys.getenv(names(vars), unset = NA); do.call(Sys.setenv, as.list(vars))
  on.exit(for (v in names(vars)) if (is.na(old[[v]])) Sys.unsetenv(v) else do.call(Sys.setenv, setNames(list(old[[v]]), v)))
  log <- file.path(WORK, "do", paste0(basename(script), ".log"))
  st <- system2(file.path(R.home("bin"), "Rscript"), shQuote(script), stdout = log, stderr = log)
  if (st != 0) stop(script, " failed:\n", paste(tail(readLines(log, warn = FALSE), 15), collapse = "\n"), call. = FALSE)
  cat("  ", script, "done\n")
}
v2 <- function() stopifnot(file.copy(file.path(WORK, "data", "WFP_Chad_2018-2023_20261105.dta"), file.path(WORK, "data", "WFP_Chad_2018-2023_20261105_v2.dta")))
cat("Rerunning the merge\n")
for (n in 12:14) run_do(n); v2()                                    # do-file 15: in do-file 12 now
for (n in 16:20) run_do(n)
for (s in c("prepare_cost_data", "prepare_community_costs", "prepare_household_costs", "prepare_household_cost_module")) run_r(file.path("costs", paste0(s, ".R")))
for (n in 21:22) run_do(n)
run_r("merge/23_WFP_Chad_fix_coping_ABI.R"); run_do(23)
run_r("merge/24_WFP_Chad_add_dropped_variables.R"); run_do(24)
run_r("merge/25_WFP_Chad_fix_education_activity.R"); run_do(25)
for (n in 27:28) run_do(n)
run_r("merge/29_WFP_Chad_keep_set_to_missing.R"); run_do(29)
for (n in 30:33) run_do(n)

# ---- 3. The rerun must give the merged file's households unchanged ------------------------------------------------
A <- read_dta(file.path(DIR_MERGED, MERGED)); B <- read_dta(file.path(WORK, "data", MERGED))
a <- zap_labels(A); b <- zap_labels(B); a$ID <- as.character(a$ID); b$ID <- as.character(b$ID)
stopifnot(identical(names(A), names(B)), setequal(b$ID, c(a$ID, restored)), identical(b$ID[!b$ID %in% restored], a$ID))
num <- function(z) if (inherits(z, c("Date", "POSIXt"))) as.numeric(z) else z
same <- function(x, y) { x <- num(x); y <- num(y)
  if (is.character(x) || is.character(y)) { x <- as.character(x); y <- as.character(y); x[is.na(x)] <- ""; y[is.na(y)] <- ""; return(x == y) }
  (is.na(x) & is.na(y)) | (!is.na(x) & !is.na(y) & abs(x - y) < 1e-6 * pmax(1, abs(x))) }
bb <- b[match(a$ID, b$ID), ]
diff <- vapply(names(a), function(v) sum(!same(a[[v]], bb[[v]])), 0)
labs <- all(vapply(names(A), function(v) identical(attr(A[[v]], "label"), attr(B[[v]], "label")) && identical(attr(A[[v]], "labels"), attr(B[[v]], "labels")), TRUE))
if (any(diff > 0) || !labs) stop("The rerun changes the merged file's households: ", paste(names(diff)[diff > 0], collapse = ", "), call. = FALSE)
cat("Rerun check: the", nrow(a), "households are identical in all", ncol(a), "columns, with the same labels.\n")

# ---- 4. The 14 restored households ----------------------------------------------------------------------------------
out <- B[as.character(B$ID) %in% restored, ]
stopifnot(nrow(out) == 14, all(zap_labels(out$ROUND) == 5))
write_dta(out, file.path(DIR_MODULES, "WFP_Chad_restored_households.dta"))
cat("Written:", nrow(out), "households to", file.path(DIR_MODULES, "WFP_Chad_restored_households.dta"), "\n")
