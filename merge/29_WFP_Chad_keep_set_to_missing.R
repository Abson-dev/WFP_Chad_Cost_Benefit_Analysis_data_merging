# Rebuilds, from the raw files, the answers that the harmonisation set to missing although they carry a real label,
# for do-file 29 (decision of 27 November 2026: these answers are kept, not set to missing).
#
#   - Food sources, 2018 Baseline (FCSStapSRf ... FCSCondSRf): "Autre à préciser" (raw code 8) was set to missing by
#     Rmd 04, as WFP's 10-source scale has no "Other". It becomes the new code 11 "Other (to be specified)". The other
#     raw codes are recoded as Rmd 04 does (1->1, 2->5, 3->6, 4->8, 5->9, 6->10, 7->2), so do-file 29 can check them.
#   - HHHMainActivity:
#       2018 Baseline "Pas autre" (code 15), left out by Rmd 02 and script 25, is kept as code 15 "Pas d'autre
#       activité"; HHHMainActivityGroup gets a 10th group of the same name.
#       2019 Annual, 2020 Annual and 2021 PDM (11-category list): "Agriculture", "Elevage", "Agriculture-Elevage" and
#       "Petit commerce" do not say for consumption or for sale, or whether food, so none of the 14 detailed codes
#       fits. They get new codes: 16 Agriculture (but non précisé), 17 Élevage (but non précisé), 18 Agriculture et
#       élevage (but non précisé), 19 Petit commerce (type non précisé). The other answers are rebuilt as script 25 does.
#   - Shocks, 2021 Annual: the theft follow-ups (food impact, recovery now and in a year) and the death recovery in a
#     year hold answers for all 1,431 households, most without the shock. The harmonised variables keep only the
#     answers of households with the shock (Rmd 28); the raw columns are added unchanged as ShkImpFood_Theft_raw,
#     ShkRecNow_Theft_raw, ShkRec1y_Theft_raw and ShkRec1y_Death_raw (raw codes: impact 5 = don't know, 6 = refused).
#
# Output: WFP_Chad_keep_set_to_missing.dta in the module folder, one row per household of the merged file.

suppressMessages({ library(haven); library(readxl) })
DIR_INPUT <- Sys.getenv("WFP_INPUT_DIR", "C:/Users/AHema/OneDrive - CGIAR/Desktop/WFP Resilience dataset/data/input_data/Chad")
DIR_MODULES <- Sys.getenv("WFP_MODULES_DIR", "C:/Users/AHema/OneDrive - CGIAR/Desktop/WFP Resilience dataset/data/output_data/Chad")
DIR_MERGED <- Sys.getenv("WFP_MERGED_DIR", "C:/Users/AHema/OneDrive - CGIAR/Desktop/2024/WFP/CBA - Chad/data")
MERGED <- "WFP_Chad_2018-2023_20261127_v13.dta"

hv <- as.data.frame(read_excel(file.path(DIR_INPUT, "Chad_Harmonization.xlsx"), "variables_harmonization"))
he <- as.data.frame(read_excel(file.path(DIR_INPUT, "Chad_Harmonization_extension.xlsx"), "variables_harmonization"))
de <- as.data.frame(read_excel(file.path(DIR_INPUT, "Chad_Harmonization.xlsx"), "description"))
x <- zap_labels(read_dta(file.path(DIR_MERGED, MERGED), col_select = c(ID, ROUND)))
norm <- function(s) gsub("\\s+", " ", trimws(tolower(iconv(s, from = "UTF-8", to = "ASCII//TRANSLIT"))))

# Raw rows of a round, in the merged file's order (first occurrence of an ID, as in do-file 12).
raw_round <- function(ds, round) {
  r <- read_sav(file.path(DIR_INPUT, de$Data[de$Name == ds]))
  ids <- as.character(zap_labels(r[[hv[hv$NewVariable_Name == "ID", ds]]]))
  keep <- !duplicated(ids)
  here <- which(x$ROUND == round)
  j <- match(as.character(x$ID[here]), ids[keep])
  if (anyNA(j)) stop(ds, ": ", sum(is.na(j)), " households of the merged file have no raw row.", call. = FALSE)
  list(r = r[keep, ][j, ], here = here)
}
check_labels <- function(z, expected, what) {
  vl <- attr(z, "labels", exact = TRUE)
  got <- norm(names(vl)[match(seq_along(expected), vl)])
  if (!identical(got, norm(expected))) stop(what, ": raw value labels are not the expected ones: ", paste(got, collapse = "; "), call. = FALSE)
}

FCS_SRC <- c("FCSStapSRf", "FCSPulseSRf", "FCSDairySRf", "FCSPrSRf", "FCSVegSRf", "FCSFruitSRf", "FCSFatSRf", "FCSSugarSRf", "FCSCondSRf")
SRC18 <- c("Propre production (agricole, animale)", "Achat en espèce", "Emprunt/Achat à crédit", "Troc travail ou biens contre des aliments",
           "Dons des parents/famille/amis", "Aide alimentaire (PAM, ONG…)", "Chasse/Pêche/Cueillette", "Autre à préciser.")
SRC_MAP <- c(1, 5, 6, 8, 9, 10, 2, 11)            # Rmd 04's recode, with 8 "Autre à préciser" -> 11
GROUP_OF_14 <- c(1, 1, 2, 2, 5, 4, 5, 7, 7, 6, 5, 8, 8, 9, 10)   # script 25's groups; 15 "Pas autre" -> 10
ACT11 <- list("agriculture" = c(16, 1), "elevage" = c(17, 2), "agriculture-elevage" = c(18, 3), "peche" = c(6, 4),
              "petit commerce" = c(19, 5), "commerce de gros" = c(11, 5), "enseignant" = c(10, 6),
              "emploi salarial" = c(10, 6), "artisanat/petit metier" = c(9, 7), "macon/charpentier" = c(9, 7),
              "autre" = c(14, 9))
ACT_ROUNDS <- c(Chad_ea_2019 = 2, Chad_ea_2020 = 4, Chad_pdm_2021 = 5)
SHK <- c(ShkImpFood_Theft = "impact", ShkRecNow_Theft = "recovery", ShkRec1y_Theft = "recovery", ShkRec1y_Death = "recovery")
IMPACT_RAW <- c("Pas d'impact ;", "Légère diminution ;", "Forte diminution ;", "Pire que jamais ;", "Ne sait pas ;", "Refus.")
RECOVERY_RAW <- c("La capacité à satisfaire les besoins alimentaires est pire qu'avant le choc.",
                  "La capacité à satisfaire les besoins alimentaires est la même qu'avant le choc.",
                  "La capacité à satisfaire les besoins alimentaires est meilleure qu'avant le choc.")

out <- data.frame(ID = x$ID, HHHMainActivity_fix = NA_real_, HHHMainActivityGroup_fix = NA_real_)
for (v in FCS_SRC) out[[paste0(v, "_fix")]] <- NA_real_
for (v in names(SHK)) out[[paste0(v, "_raw")]] <- NA_real_

# 2018 Baseline: food sources and main activity
b <- raw_round("Chad_baseline_2018", 1)
for (v in FCS_SRC) {
  z <- b$r[[hv[hv$NewVariable_Name == v, "Chad_baseline_2018"]]]
  check_labels(z, SRC18, paste("2018", v))
  code <- as.numeric(zap_labels(z))
  stopifnot(all(code %in% c(1:8, NA)))
  out[[paste0(v, "_fix")]][b$here] <- SRC_MAP[code]
}
z <- b$r[[hv[hv$NewVariable_Name == "HHHMainActivity", "Chad_baseline_2018"]]]
vl <- attr(z, "labels", exact = TRUE)
stopifnot(norm(names(vl)[vl == 15]) == "pas autre", norm(names(vl)[vl == 1]) == "agriculture pour consommation")
code <- as.numeric(zap_labels(z)); stopifnot(all(code %in% c(1:15, NA)))
out$HHHMainActivity_fix[b$here] <- code
out$HHHMainActivityGroup_fix[b$here] <- GROUP_OF_14[code]

# 2019 Annual, 2020 Annual, 2021 PDM: main activity on the 11-category list
for (ds in names(ACT_ROUNDS)) {
  a <- raw_round(ds, ACT_ROUNDS[[ds]])
  z <- a$r[[hv[hv$NewVariable_Name == "HHHMainActivity", ds]]]
  raw <- zap_labels(z)
  lab <- if (is.character(raw)) ifelse(nzchar(trimws(raw)), raw, NA_character_) else {
    vl <- attr(z, "labels", exact = TRUE); unname(setNames(names(vl), vl)[as.character(raw)]) }
  if (!is.character(raw) && any(!is.na(raw) & is.na(lab))) stop(ds, ": main activity codes without a label.", call. = FALSE)
  k <- norm(lab)
  unknown <- unique(lab[!is.na(k) & !k %in% names(ACT11)])
  if (length(unknown)) stop(ds, " HHHMainActivity: labels not in the crosswalk: ", paste(unknown, collapse = "; "), call. = FALSE)
  out$HHHMainActivity_fix[a$here] <- vapply(k, function(s) if (is.na(s)) NA_real_ else ACT11[[s]][1], 0)
  out$HHHMainActivityGroup_fix[a$here] <- vapply(k, function(s) if (is.na(s)) NA_real_ else ACT11[[s]][2], 0)
}

# 2021 Annual: raw copies of the four shock follow-ups
s <- raw_round("Chad_ea_2021", 6)
for (v in names(SHK)) {
  z <- s$r[[he[he$NewVariable_Name == v, "Chad_ea_2021"]]]
  check_labels(z, if (SHK[[v]] == "impact") IMPACT_RAW else RECOVERY_RAW, paste("2021 Annual", v))
  code <- as.numeric(zap_labels(z))
  stopifnot(all(code %in% c(if (SHK[[v]] == "impact") 1:6 else 1:3, NA)))
  out[[paste0(v, "_raw")]][s$here] <- code
}

IMPACT_LABELS <- c("No impact" = 1, "Slight decrease" = 2, "Strong decrease" = 3, "Worse than ever" = 4, "Don't know (raw code)" = 5, "Refused (raw code)" = 6)
RECOVERY_LABELS <- c("Worse than before the shock" = 1, "Same as before the shock" = 2, "Better than before the shock" = 3)
SHK_TEXT <- c(ShkImpFood_Theft = "Impact on food consumption: theft or destruction of property",
              ShkRecNow_Theft = "Ability to meet food needs now: theft or destruction of property",
              ShkRec1y_Theft = "Ability to meet food needs in a year: theft or destruction of property",
              ShkRec1y_Death = "Ability to meet food needs in a year: death of a household member")
for (v in names(SHK)) {
  out[[paste0(v, "_raw")]] <- labelled(out[[paste0(v, "_raw")]], if (SHK[[v]] == "impact") IMPACT_LABELS else RECOVERY_LABELS,
                                       label = paste0(SHK_TEXT[[v]], ", raw answer of all households (2021 Annual)"))
}
write_dta(out, file.path(DIR_MODULES, "WFP_Chad_keep_set_to_missing.dta"))
cat("Written:", nrow(out), "households\n")
print(table(ROUND = x$ROUND, Activity = as.numeric(out$HHHMainActivity_fix), useNA = "ifany")[c(1, 2, 4, 5), ])
print(table(ROUND = x$ROUND, Group = as.numeric(out$HHHMainActivityGroup_fix), useNA = "ifany")[c(1, 2, 4, 5), ])
for (v in FCS_SRC) cat(v, "Other:", sum(out[[paste0(v, "_fix")]] == 11, na.rm = TRUE), "\n")
for (v in names(SHK)) cat(v, "raw answers:", sum(!is.na(out[[paste0(v, "_raw")]])), "\n")
