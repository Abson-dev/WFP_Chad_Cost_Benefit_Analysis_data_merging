# Statistics of the original (raw SPSS) files against the merged file, variable by variable and round by round.
# Sourced by prepare_app_data.R, which has already read the raw files (raw), the merged file (x, final_lab), the two
# workbooks (hv, ext) and the rounds (cfg_rounds). Writes three tables of aggregates and adds checks:
#   original_vs_merged_variables.csv   one row per variable and round: answers, mean, median, min, max on both sides,
#                                      households with the same value, and a status
#   original_vs_merged_categories.csv  how each raw code became a merged code (coded variables, 40 values or fewer)
#   original_vs_merged_indicators.csv  FCS and rCSI computed from the raw items, against the merged file
# National figures by round only. Identifiers, places, GPS and dates of interview are left out; text is only counted;
# category counts under 5 households are blank.

say("Original files against the merged file...")
OVM_MIN_COUNT <- 5
OVM_MAX_CATEGORIES <- 40
OVM_STATUS <- c(identical = "Identical", coverage = "Same values, different number of answers",
                differ = "Values differ: recoded on purpose, or a defect", built = "Built in the merge (no raw column)",
                absent = "Not in the merged file", other_name = "Merged under another name", excluded = "Left out on purpose",
                text = "Text: answers counted only", date = "Date: answers counted only",
                none = "No household answered in both")

# Workbook variables that are not in the merged file on purpose, with their reason (rounds empty = every round).
ovm_excluded <- readr::read_csv("config/excluded_variables.csv", show_col_types = FALSE, col_types = readr::cols(.default = "c"))
ovm_exclusion <- function(v, rid) {
  e <- ovm_excluded[ovm_excluded$variable == v, ]
  if (!nrow(e)) return(NULL)
  e <- e[is.na(e$rounds) | vapply(strsplit(as.character(ifelse(is.na(e$rounds), "", e$rounds)), " "), function(r) rid %in% r, TRUE), ]
  if (nrow(e)) e[1, ] else NULL
}
ovm_source <- function(ds, v) { s <- source_any(ds, v); if (!is.na(s) && s %in% names(raw[[ds]])) s else NA_character_ }
# The raw row of each merged household of a round, in the merged file's order (first row of an ID, as in do-file 12).
ovm_index <- list()
for (i in seq_len(nrow(cfg_rounds))) {
  ds <- cfg_rounds$dataset[i]; ids <- raw_ids(ds); keep <- which(!duplicated(ids))
  ovm_index[[ds]] <- keep[match(x$ID[x$round_id == cfg_rounds$round_id[i]], ids[keep])]
}
ovm_vars <- setdiff(unique(ALL_MAPPED), c(SENSITIVE_META, "SvyDatePDM"))
ovm_nonmiss <- function(z) if (is.character(z)) !is.na(z) & nzchar(trimws(z)) else !is.na(z)
ovm_stats <- function(z) { z <- z[!is.na(z)]; if (!length(z)) return(rep(NA_real_, 4)); c(mean(z), stats::median(z), min(z), max(z)) }
ovm_label <- function(code, vl) {
  if (is.na(code)) return("(missing)")
  if (is.null(vl)) return("")
  m <- names(vl)[match(code, vl)]
  if (is.na(m)) "" else clean_text(m)
}

OVM_DK <- "ne sait pas|sait pas|refus|ne souhaite|je ne sais|don.t know|nsp"
ovm_rows <- list(); ovm_cats <- list(); ovm_lost <- list()
for (i in seq_len(nrow(cfg_rounds))) {
  ds <- cfg_rounds$dataset[i]; rid <- cfg_rounds$round_id[i]
  xr <- x[x$round_id == rid, ]; idx <- ovm_index[[ds]]
  for (v in ovm_vars) {
    s <- ovm_source(ds, v)
    in_merged <- v %in% names(x)
    if (is.na(s) && (!in_merged || !any(ovm_nonmiss(xr[[v]])))) next
    raw_all <- if (!is.na(s)) raw[[ds]][[s]] else NULL
    raw_m <- if (!is.na(s)) haven::zap_labels(raw_all)[idx] else NULL
    mer <- if (in_merged) xr[[v]] else NULL
    is_text <- (!is.null(raw_m) && is.character(raw_m)) || (!is.null(mer) && is.character(mer))
    is_date <- !is.null(raw_all) && inherits(raw_all, c("Date", "POSIXt"))
    a <- if (!is.null(raw_m) && !is_text && !is_date) suppressWarnings(as.numeric(raw_m)) else NULL
    b <- if (!is.null(mer) && !is_text && !is_date) suppressWarnings(as.numeric(mer)) else NULL
    k <- if (!is.null(a) && !is.null(b)) !is.na(a) & !is.na(b) else logical(0)
    n_raw <- if (!is.null(raw_m)) sum(ovm_nonmiss(raw_m)) else NA_integer_
    n_mer <- if (!is.null(mer)) sum(ovm_nonmiss(mer)) else NA_integer_
    same <- if (any(k)) sum(a[k] == b[k]) else NA_integer_
    pct <- if (any(k)) round(100 * mean(a[k] == b[k]), 1) else NA_real_
    # A recode gives each raw code one merged code. Households whose merged code is not the usual one for their raw
    # code point to a conditional rule or misaligned households (coded variables only).
    incons <- if (any(k) && length(unique(a[k])) <= 30) { t <- table(a[k], b[k]); sum(k) - sum(apply(t, 1, max)) } else NA_integer_
    # An exclusion applies in its rounds, also when the variable exists in the merged file for other rounds.
    ex <- ovm_exclusion(v, rid)
    if (!is.null(ex) && in_merged && any(ovm_nonmiss(xr[[v]]))) stop(v, " is listed as left out in ", rid, " but has answers there.", call. = FALSE)
    status <- if (is.na(s)) OVM_STATUS[["built"]] else if (!is.null(ex)) OVM_STATUS[[if (!is.na(ex$merged_as)) "other_name" else "excluded"]] else
      if (!in_merged) OVM_STATUS[["absent"]] else if (is_text) OVM_STATUS[["text"]] else
      if (is_date) OVM_STATUS[["date"]] else if (!any(k)) OVM_STATUS[["none"]] else if (pct == 100 && n_raw == n_mer) OVM_STATUS[["identical"]] else
      if (pct == 100) OVM_STATUS[["coverage"]] else OVM_STATUS[["differ"]]
    sr <- if (!is.null(a)) ovm_stats(a) else rep(NA_real_, 4)
    sm <- if (!is.null(b)) ovm_stats(b) else rep(NA_real_, 4)
    ovm_rows[[length(ovm_rows) + 1]] <- data.frame(
      round_id = rid, variable = v, family = family_of(v),
      workbook = if (v %in% ext$NewVariable_Name) "2026 modules" else "First harmonisation",
      raw_column = if (is.na(s)) NA_character_ else s,
      raw_rows_answered = if (!is.null(raw_all)) sum(ovm_nonmiss(haven::zap_labels(raw_all))) else NA_integer_,
      raw_answered = n_raw, merged_answered = n_mer,
      raw_mean = sr[1], merged_mean = sm[1], raw_median = sr[2], merged_median = sm[2],
      raw_min = sr[3], merged_min = sm[3], raw_max = sr[4], merged_max = sm[4],
      compared = sum(k), same_value = same, pct_same = pct, recode_inconsistent = incons, status = status,
      note = if (is.null(ex)) NA_character_ else if (!is.na(ex$merged_as)) paste0("Merged as ", ex$merged_as, ". ", ex$reason) else ex$reason,
      stringsAsFactors = FALSE)

    # Raw answers with a real label (not "don't know" or a refusal) that are missing in the merged file.
    if (is.null(ex) && !is.null(raw_m) && !is_date && !is.null(mer) && !is.character(mer)) {
      bm <- suppressWarnings(as.numeric(mer))
      if (is.character(raw_m)) {
        lost <- ovm_nonmiss(raw_m) & is.na(bm)
        lab <- clean_text2(raw_m[lost]); code <- rep(NA_real_, sum(lost))
      } else {
        lost <- !is.na(a) & is.na(bm)
        code <- a[lost]; lab <- vapply(code, ovm_label, "", vl = attr(raw_all, "labels", exact = TRUE))
      }
      real <- nzchar(lab) & !grepl(OVM_DK, lab, ignore.case = TRUE) & !code %in% c(888, 999, 8888, 9999)
      if (any(real)) {
        g <- count(data.frame(raw_code = code[real], raw_label = lab[real]), raw_code, raw_label, name = "households")
        ovm_lost[[length(ovm_lost) + 1]] <- data.frame(round_id = rid, variable = v, g, stringsAsFactors = FALSE)
      }
    }

    # How each raw code became a merged code, for coded variables with few values.
    if (!is.null(a) && !is.null(b)) {
      raw_vl <- attr(raw_all, "labels", exact = TRUE); mer_vl <- attr(final_lab[[v]], "labels", exact = TRUE)
      if ((!is.null(raw_vl) || !is.null(mer_vl)) && length(unique(c(a[!is.na(a)], b[!is.na(b)]))) <= OVM_MAX_CATEGORIES) {
        tab <- as.data.frame(table(raw_code = a, merged_code = b, useNA = "ifany"), stringsAsFactors = FALSE)
        tab <- tab[tab$Freq > 0, ]
        if (nrow(tab)) {
          rc <- suppressWarnings(as.numeric(tab$raw_code)); mc <- suppressWarnings(as.numeric(tab$merged_code))
          key <- function(z) ifelse(is.na(z), "NA", format(z, scientific = FALSE, trim = TRUE))
          rt <- table(key(a)); mt <- table(key(b))
          ovm_cats[[length(ovm_cats) + 1]] <- data.frame(
            round_id = rid, variable = v, raw_code = rc, raw_label = vapply(rc, ovm_label, "", vl = raw_vl),
            merged_code = mc, merged_label = vapply(mc, ovm_label, "", vl = mer_vl), households = tab$Freq,
            raw_code_total = as.integer(rt[key(rc)]), merged_code_total = as.integer(mt[key(mc)]), stringsAsFactors = FALSE)
        }
      }
    }
  }
}
ovm_variables <- bind_rows(ovm_rows) |>
  mutate(across(c(raw_mean, merged_mean, raw_median, merged_median, raw_min, merged_min, raw_max, merged_max), ~ round(.x, 3)))
ovm_categories <- bind_rows(ovm_cats) |>
  mutate(pct_of_raw_code = round(100 * households / raw_code_total, 1),
         same_code = (is.na(raw_code) & is.na(merged_code)) | (!is.na(raw_code) & !is.na(merged_code) & raw_code == merged_code),
         suppressed = households < OVM_MIN_COUNT) |>
  mutate(across(c(households, raw_code_total, merged_code_total), ~ ifelse(.x < OVM_MIN_COUNT, NA, .x)),
         pct_of_raw_code = ifelse(suppressed, NA, pct_of_raw_code)) |>
  arrange(match(round_id, cfg_rounds$round_id), match(variable, ovm_vars), raw_code, merged_code)

# FCS and rCSI from the raw items, through the workbook's mapping, against the merged scores.
OVM_FCS_W <- c(FCSStap = 2, FCSPulse = 3, FCSDairy = 4, FCSPr = 4, FCSVeg = 1, FCSFruit = 1, FCSFat = .5, FCSSugar = .5)
OVM_RCSI_W <- c(rCSILessQlty = 1, rCSIBorrow = 2, rCSIMealNb = 1, rCSIMealSize = 1, rCSIMealAdult = 3)
ovm_score <- function(ds, w) {
  cols <- vapply(names(w), function(v) ovm_source(ds, v), "")
  if (anyNA(cols)) return(NULL)
  m <- sapply(cols, function(s) suppressWarnings(as.numeric(haven::zap_labels(raw[[ds]][[s]])))[ovm_index[[ds]]])
  as.numeric(m %*% w)
}
ovm_ind <- list()
for (i in seq_len(nrow(cfg_rounds))) {
  ds <- cfg_rounds$dataset[i]; rid <- cfg_rounds$round_id[i]; xr <- x[x$round_id == rid, ]
  f_raw <- ovm_score(ds, OVM_FCS_W); r_raw <- ovm_score(ds, OVM_RCSI_W)
  one <- function(ind, unit, rv, mv, fun) data.frame(
    round_id = rid, indicator = ind, unit = unit,
    raw_households = if (is.null(rv)) NA_integer_ else sum(!is.na(rv)), raw_value = if (is.null(rv)) NA_real_ else fun(rv),
    merged_households = sum(!is.na(mv)), merged_value = fun(mv), stringsAsFactors = FALSE)
  pb <- function(f) 100 * mean(f <= 42, na.rm = TRUE)
  avg <- function(f) mean(f, na.rm = TRUE)
  ovm_ind[[i]] <- rbind(one("Mean FCS", "score", f_raw, xr$FCS, avg), one("Poor + borderline FCS (28/42)", "%", f_raw, xr$FCS, pb),
                        one("Mean rCSI", "score", r_raw, xr$rCSI, avg))
}
# A known difference is explained here; any other one fails the check below.
OVM_EXPLAINED <- c(R03 = "Fixed on purpose: the merged FCS takes the analysts' SCA, as the raw day counts give implausible scores (do-file 15).")
ovm_indicators <- bind_rows(ovm_ind) |>
  mutate(difference = round(merged_value - raw_value, 3), raw_value = round(raw_value, 3), merged_value = round(merged_value, 3),
         note = case_when(
           is.na(raw_value) ~ "Not computable from the raw items: an item has no raw column in this round.",
           abs(difference) < 0.05 ~ "Same.",
           grepl("FCS", indicator) & round_id %in% names(OVM_EXPLAINED) ~ unname(OVM_EXPLAINED[round_id]),
           raw_households != merged_households ~ sprintf("Differs by the households scored: %d in the merged file, %d from the raw items.", merged_households, raw_households),
           TRUE ~ "Unexplained difference."))

n_unexplained <- sum(ovm_indicators$note == "Unexplained difference.")
add_check("Original files", "FCS and rCSI from the raw items equal the merged scores, or the difference is explained",
          pass_if(n_unexplained == 0), sprintf("%d unexplained", n_unexplained), "0",
          sprintf("Mean FCS, poor + borderline FCS and mean rCSI in %d rounds, recomputed from the raw items through the workbook.", nrow(cfg_rounds)))
st_count <- table(factor(ovm_variables$status, OVM_STATUS))
add_check("Original files", "Every mapped variable is compared with its raw column", pass_if(st_count[[OVM_STATUS[["none"]]]] == 0, "warn"),
          sprintf("%d of %s variable-rounds identical; %d differ", st_count[[OVM_STATUS[["identical"]]]], format(nrow(ovm_variables), big.mark = ","),
                  st_count[[OVM_STATUS[["differ"]]]]),
          "No variable without a household answered in both",
          sprintf("%d variable-rounds have a raw column but no household answered in both files. Values that differ are mostly recodes: see the Original vs merged page.",
                  st_count[[OVM_STATUS[["none"]]]]))

n_absent <- st_count[[OVM_STATUS[["absent"]]]]
absent_vars <- unique(ovm_variables$variable[ovm_variables$status == OVM_STATUS[["absent"]]])
add_check("Original files", "Every workbook variable with a raw column is merged, or left out on purpose with its reason",
          pass_if(n_absent == 0), sprintf("%d variable-rounds missing", n_absent), "0",
          if (n_absent) paste("Missing:", paste(utils::head(absent_vars, 15), collapse = ", ")) else
            sprintf("%d variable-rounds left out on purpose or merged under another name: app/config/excluded_variables.csv.",
                    st_count[[OVM_STATUS[["excluded"]]]] + st_count[[OVM_STATUS[["other_name"]]]]))
unused_ex <- setdiff(ovm_excluded$variable, ovm_variables$variable[ovm_variables$status %in% OVM_STATUS[c("excluded", "other_name")]])
add_check("Original files", "Every entry of the exclusion list is still needed", pass_if(!length(unused_ex), "warn"),
          sprintf("%d unused", length(unused_ex)), "0", if (length(unused_ex)) paste("Now merged or unmapped:", paste(unused_ex, collapse = ", ")) else "")
# Every labelled raw answer that is missing in the merged file must match a documented rule (variable, rounds, and a
# pattern on the raw label; empty rounds or labels = any).
ovm_documented <- readr::read_csv("config/documented_missing.csv", show_col_types = FALSE, col_types = readr::cols(.default = "c"))
ovm_rule <- function(v, rid, lab) {
  d <- ovm_documented
  for (i in which(d$variable == v)) {
    in_round <- is.na(d$rounds[i]) || rid %in% strsplit(d$rounds[i], " ")[[1]]
    if (in_round && (is.na(d$raw_labels[i]) || grepl(d$raw_labels[i], lab, ignore.case = TRUE))) return(i)
  }
  NA_integer_
}
ovm_lost <- bind_rows(ovm_lost)
if (!nrow(ovm_lost)) ovm_lost <- data.frame(round_id = character(), variable = character(), raw_code = numeric(), raw_label = character(), households = integer())
rule <- mapply(ovm_rule, ovm_lost$variable, ovm_lost$round_id, ovm_lost$raw_label)
ovm_lost$reason <- ifelse(is.na(rule), "Not documented: a defect until a rule explains it.", ovm_documented$reason[rule])
unused_rules <- setdiff(seq_len(nrow(ovm_documented)), rule)
n_lost_bad <- sum(ovm_lost$households[is.na(rule)])
bad <- unique(paste(ovm_lost$variable, ovm_lost$round_id)[is.na(rule)])
add_check("Original files", "No labelled raw answer becomes missing in the merged file without a documented rule",
          pass_if(n_lost_bad == 0), sprintf("%s answers not documented", format(n_lost_bad, big.mark = ",")), "0",
          if (n_lost_bad) paste("Variable-rounds:", paste(utils::head(bad, 15), collapse = ", ")) else
            sprintf("%s labelled answers set to missing on purpose, in %d variable-rounds: app/config/documented_missing.csv.",
                    format(sum(ovm_lost$households), big.mark = ","), nrow(unique(ovm_lost[c("variable", "round_id")]))))
add_check("Original files", "Every documented missing-answer rule is still needed", pass_if(!length(unused_rules), "warn"),
          sprintf("%d unused", length(unused_rules)), "0",
          if (length(unused_rules)) paste("Unused:", paste(ovm_documented$variable[unused_rules], collapse = ", ")) else "")
# Every coded variable is a consistent recode of its raw column (one merged code per raw code), except where a known
# rule uses another answer.
OVM_CONDITIONAL <- data.frame(variable = "ArgentContreTravail", rounds = "R06 R07 R08 R09 R10",
                              reason = "Yes to food for assets counts as Yes to cash for assets (WFP Chad; do-file 13)")
cond_rule <- function(v, rid) any(OVM_CONDITIONAL$variable == v & vapply(strsplit(OVM_CONDITIONAL$rounds, " "), function(r) rid %in% r, TRUE))
incons <- ovm_variables[!is.na(ovm_variables$recode_inconsistent) & ovm_variables$recode_inconsistent > 0, ]
incons_ok <- mapply(cond_rule, incons$variable, incons$round_id)
coded_n <- sum(!is.na(ovm_variables$recode_inconsistent))
add_check("Original files", "Every coded variable is a consistent recode of its raw column, or follows a known rule", pass_if(all(incons_ok)),
          sprintf("%d of %d coded variable-rounds consistent; %d follow a known rule; %d unexplained", coded_n - nrow(incons), coded_n, sum(incons_ok), sum(!incons_ok)), "0 unexplained",
          if (any(!incons_ok)) paste("Unexplained:", paste(head(paste(incons$variable, incons$round_id)[!incons_ok], 15), collapse = ", ")) else
            sprintf("Each raw code becomes one merged code, so differences between raw and merged values are recodes, not misaligned households. Known rule: %s (%s households, %s).",
                    OVM_CONDITIONAL$reason[1], format(sum(incons$recode_inconsistent[incons_ok]), big.mark = ","), gsub(" ", ", ", OVM_CONDITIONAL$rounds[1])))
# Answers are counted by raw label; text answers are summarised to their label, which can hold a respondent's words:
# only coded answers are written with their label, text answers with their count.
ovm_lost_out <- ovm_lost |>
  mutate(raw_label = ifelse(is.na(raw_code), "(text answer)", raw_label)) |>
  group_by(round_id, variable, raw_code, raw_label, reason) |> summarise(households = sum(households), .groups = "drop") |>
  mutate(households = ifelse(households < OVM_MIN_COUNT, NA, households)) |>
  arrange(match(round_id, cfg_rounds$round_id), variable, raw_code)
write_out(ovm_lost_out, "original_vs_merged_lost.csv")
write_out(ovm_variables, "original_vs_merged_variables.csv")
write_out(ovm_categories, "original_vs_merged_categories.csv")
write_out(ovm_indicators, "original_vs_merged_indicators.csv")
