# Links the child (6-23 months) and women's (15-49 years) diet records to their households, and writes them as two
# person-level files. The merged household file is not changed.
#
# Why (issue "Child and women's diet cannot be linked to households"): in the 2021 Annual, 2022 PDM, 2022 Annual and
# 2023 PDM the household file stacks 2 to 4 survey forms (@_xform_id), each numbering its households from 1 in
# @_index. The diet repeat files point to their household by @_parent_index only: their @_xform_id, @_uuid and
# @_submission_time are empty. Rmds 09 and 10 joined on @_parent_index alone, so a child matched one household in every
# form (3,371 child rows for 2,206 raw children).
#
# How: a repeat file is a stack of one block per form, in an order of its own; @_index restarts at 1 in each block.
# Each block is paired with the form for which the most households have as many diet rows as they reported
# (HHSize623_MAD children, HHSize1549F_MDDW women). The script tries every pairing and stops unless the best one is
# clearly ahead of the next. A record is then linked to the household of its form with @_index = @_parent_index,
# and takes the household's ID as the merged file builds it (@_id; the row number in the 2022 PDM). The 2023 Annual has
# one form, so this changes nothing there; its share of households whose count matches (about 98%) is the benchmark
# for the other rounds.
#
# Answers are recoded from their value labels (the 2023 Annual uses 0/1/888, the other rounds 1/2/3) to
# 0 Non, 1 Oui, 888 Ne sait pas; sex to 0 Femme, 1 Homme, as Rmd 09 does. Names and dates of birth are dropped.
#
# Indicators, per person (WHO and UNICEF 2021 for infant and young child feeding; FAO 2021 for MDD-W). "Ne sait pas"
# counts as no.
#   Children, 8 groups: breast milk; grains, roots and tubers (cereals, white roots, thin porridge, fortified foods);
#   pulses, nuts and seeds; dairy (milk, yoghurt, formula, or any milk feed); flesh foods (organ meat, meat, fish);
#   eggs; vitamin A-rich fruits and vegetables (orange vegetables, dark green leaves, orange fruits, red palm oil);
#   other fruits and vegetables. Micronutrient powders and enriched formula are not a food group.
#   MDD: 5 groups or more. MMF: breastfed, solid or soft meals >= 2 at 6-8 months and >= 3 at 9-23 months; not
#   breastfed, meals + milk feeds >= 4 with at least one meal. MMFF (not breastfed): milk feeds >= 2.
#   MAD: breastfed, MDD and MMF; not breastfed, MDD, MMF and MMFF.
#   Women, 10 groups: grains, roots and tubers (with WFP's super cereals); pulses; nuts and seeds; dairy; meat,
#   poultry and fish (with insects); eggs; dark green leafy vegetables; other vitamin A-rich fruits and vegetables
#   (with red palm oil); other vegetables; other fruits. MDD-W: 5 groups or more.
#
# Output, in the folder of the merged file:
#   WFP_Chad_diet_children_6-23m.dta  one row per child, with ID and ROUND of the merged file
#   WFP_Chad_diet_women_15-49.dta     one row per woman
# Records whose household is not in the merged file (no household of that index in the paired form, or a household
# removed by the merge) are left out and counted.

suppressMessages({ library(haven); library(readxl) })
DIR_INPUT <- Sys.getenv("WFP_INPUT_DIR", "C:/Users/AHema/OneDrive - CGIAR/Desktop/WFP Resilience dataset/data/input_data/Chad")
DIR_MERGED <- Sys.getenv("WFP_MERGED_DIR", "C:/Users/AHema/OneDrive - CGIAR/Desktop/2024/WFP/CBA - Chad/data")
MERGED <- "WFP_Chad_2018-2023_20261116_v11.dta"
DIET <- file.path(DIR_INPUT, "MAD_MDDW data")

de <- as.data.frame(read_excel(file.path(DIR_INPUT, "Chad_Harmonization.xlsx"), "description"))
x <- zap_labels(read_dta(file.path(DIR_MERGED, MERGED), col_select = c(ID, ROUND)))
x$ID <- as.character(x$ID)
ROUNDS <- data.frame(ds = c("Chad_ea_2021", "Chad_pdm_2022", "Chad_ea_2022", "Chad_pdm_2023", "Chad_ea_2023"),
                     round = c(6, 7, 8, 9, 10), tag = c("Decembre_2021", "Juillet_2022", "Decembre_2022", "Juillet_2023", "Decembre_2023"))
YESNO <- c("non" = 0, "oui" = 1, "ne sait pas" = 888)
norm <- function(s) gsub("\\s+", " ", trimws(tolower(iconv(s, from = "UTF-8", to = "ASCII//TRANSLIT"))))

# A labelled answer on a target scale, by its label text. Stops on a label it does not know.
by_label <- function(z, table, what) {
  vl <- attr(z, "labels", exact = TRUE); raw <- zap_labels(z)
  if (is.null(vl)) stop(what, ": no value labels", call. = FALSE)
  k <- norm(names(vl)); if (!all(k %in% names(table))) stop(what, ": unknown labels ", paste(names(vl)[!k %in% names(table)], collapse = ", "), call. = FALSE)
  if (any(!is.na(raw) & !raw %in% vl)) stop(what, ": codes without a label", call. = FALSE)
  unname(table[k][match(raw, vl)])
}
perms <- function(v) if (length(v) <= 1) list(v) else do.call(c, lapply(seq_along(v), function(i) lapply(perms(v[-i]), function(p) c(v[i], p))))

# Pair the blocks of a repeat file with the forms of the household file; return the form of every record.
pair_blocks <- function(rep, hh, count_var, what) {
  block <- cumsum(c(TRUE, diff(as.integer(rep$`@_index`)) <= 0))
  forms <- unique(hh$form)
  if (length(unique(block)) != length(forms)) stop(what, ": ", length(unique(block)), " blocks for ", length(forms), " forms", call. = FALSE)
  nb <- length(unique(block))
  same <- matrix(sapply(forms, function(f) sapply(seq_len(nb), function(b) {
    n <- table(as.integer(rep$`@_parent_index`)[block == b])
    h <- hh[hh$form == f, ]; j <- match(as.integer(names(n)), h$idx)
    sum(!is.na(j) & as.numeric(n) == h[[count_var]][j], na.rm = TRUE)
  })), nrow = nb)
  parents <- vapply(seq_len(nb), function(b) length(unique(rep$`@_parent_index`[block == b])), 0L)
  rate <- same / parents                          # share of a block's households whose count matches, by form
  score <- vapply(perms(seq_along(forms)), function(p) sum(same[cbind(seq_along(p), p)]), 0)
  best <- perms(seq_along(forms))[[which.max(score)]]
  # Each block must match its form best, and by at least 10 points over any other form.
  for (b in seq_len(nb)) {
    lead <- rate[b, best[b]] - max(c(-Inf, rate[b, -best[b]]))
    cat(sprintf("    %s block %d (%d records, %d households) -> form %s: %.0f%% match, %+.0f points over the next form\n",
                what, b, sum(block == b), parents[b], forms[best[b]], 100 * rate[b, best[b]], if (is.finite(lead)) 100 * lead else 100))
    if (length(forms) > 1 && lead < 0.10) stop(what, ": block ", b, " does not pair clearly with one form", call. = FALSE)
  }
  forms[best][block]
}

link_round <- function(r, kind) {
  ds <- r$ds
  h <- read_sav(file.path(DIR_INPUT, de$Data[de$Name == ds]))
  id <- if (ds == "Chad_pdm_2022") as.character(seq_len(nrow(h))) else as.character(zap_labels(h$`@_id`))
  hh <- data.frame(form = as.character(zap_labels(h$`@_xform_id`)), idx = as.integer(h$`@_index`), ID = id,
                   n_mad = as.numeric(h$HHSize623_MAD), n_mddw = as.numeric(h$HHSize1549F_MDDW), stringsAsFactors = FALSE)
  if (anyDuplicated(hh[, c("form", "idx")])) stop(ds, ": a form numbers two households alike", call. = FALSE)
  file <- if (kind == "child") paste0("consent_PCMADRepeat623_", r$tag, ".sav") else paste0("consent_HHSize1549F_MDDW_rpt_", r$tag, ".sav")
  rep <- read_sav(file.path(DIET, file))
  count_var <- if (kind == "child") "n_mad" else "n_mddw"
  rep_form <- pair_blocks(rep, hh, count_var, paste(ds, kind))
  key <- paste(rep_form, as.integer(rep$`@_parent_index`))
  j <- match(key, paste(hh$form, hh$idx))
  n_rows <- table(key)
  hh_count <- hh[[count_var]][j]
  out <- data.frame(ID = hh$ID[j], ROUND = r$round, form = as.numeric(rep_form),
                    link_count_match = as.numeric(as.numeric(n_rows[key]) == hh_count), stringsAsFactors = FALSE)
  in_merged <- !is.na(out$ID) & paste(out$ID, out$ROUND) %in% paste(x$ID, x$ROUND)
  # The merge keeps one row per ID (the first); a duplicated household keeps its diet records once.
  cat(sprintf("  %-14s %-5s %5d records: %5d linked, %3d with no household in the paired form, %3d whose household is not in the merged file; households whose count matches: %.1f%%\n",
              ds, kind, nrow(rep), sum(in_merged), sum(is.na(j)), sum(!is.na(j) & !in_merged),
              100 * mean(tapply(out$link_count_match[in_merged], out$ID[in_merged], `[`, 1), na.rm = TRUE)))
  list(out = out[in_merged, ], rep = rep[in_merged, ])
}

yes <- function(v) !is.na(v) & v == 1
ATTR <- function(v, lab) structure(v, label = lab)

# ---- Children 6-23 months -------------------------------------------------------------------------------------------
cat("Children 6-23 months\n")
GROUPS_CHILD <- c("PCMADStapCer", "PCMADVegOrg", "PCMADStapRoo", "PCMADVegGre", "PCMADFruitOrg", "PCMADVegFruitOth", "PCMADPrMeatO",
                  "PCMADPrMeatF", "PCMADPrEgg", "PCMADPrFish", "PCMADPulse", "PCMADDairy", "PCMADFatRpalm", "PCMADSnfChild",
                  "PCMADSnfPowd", "PCMADSnfLns")
NB_CHILD <- c("PCIYCInfFormNb", "PCIYCDairyMiNb", "PCIYCDairyYoNb", "PCIYCStapPoNb", "PCIYCMeals")
children <- do.call(rbind, lapply(seq_len(nrow(ROUNDS)), function(i) {
  l <- link_round(ROUNDS[i, ], "child"); rep <- l$rep; o <- l$out
  o$child_no <- as.numeric(zap_labels(rep$PCMAD_childnumber))
  o$MAD_sex <- by_label(rep$MAD_sex, c("femme" = 0, "homme" = 1), "MAD_sex")
  o$MAD_resp_age <- as.numeric(zap_labels(rep$MAD_resp_age))
  for (v in c("EverBreastF", "PCIYCBreastF", GROUPS_CHILD)) o[[v]] <- by_label(rep[[v]], YESNO, v)
  for (v in NB_CHILD) o[[v]] <- as.numeric(zap_labels(rep[[v]]))
  o
}))
ch <- children
milk_feeds <- rowSums(cbind(ch$PCIYCInfFormNb, ch$PCIYCDairyMiNb, ch$PCIYCDairyYoNb), na.rm = TRUE)
grp <- cbind(
  breastmilk = yes(ch$PCIYCBreastF),
  grains = yes(ch$PCMADStapCer) | yes(ch$PCMADStapRoo) | yes(ch$PCMADSnfChild) | (!is.na(ch$PCIYCStapPoNb) & ch$PCIYCStapPoNb > 0),
  pulses = yes(ch$PCMADPulse),
  dairy = yes(ch$PCMADDairy) | milk_feeds > 0,
  flesh = yes(ch$PCMADPrMeatO) | yes(ch$PCMADPrMeatF) | yes(ch$PCMADPrFish),
  eggs = yes(ch$PCMADPrEgg),
  vita = yes(ch$PCMADVegOrg) | yes(ch$PCMADVegGre) | yes(ch$PCMADFruitOrg) | yes(ch$PCMADFatRpalm),
  other_fv = yes(ch$PCMADVegFruitOth))
answered <- !is.na(ch$PCMADStapCer)
bf <- yes(ch$PCIYCBreastF)
meals <- ch$PCIYCMeals
children$MDD_groups <- ifelse(answered, rowSums(grp), NA)
children$MDD <- ifelse(answered, as.numeric(rowSums(grp) >= 5), NA)
children$MMF <- ifelse(is.na(meals) | is.na(ch$PCIYCBreastF), NA,
                       as.numeric(ifelse(bf, meals >= ifelse(ch$MAD_resp_age <= 8, 2, 3), meals + milk_feeds >= 4 & meals >= 1)))
children$MMFF <- ifelse(is.na(ch$PCIYCBreastF) | bf, NA, as.numeric(milk_feeds >= 2))
children$MAD <- ifelse(is.na(children$MDD) | is.na(children$MMF), NA,
                       as.numeric(children$MDD == 1 & children$MMF == 1 & (bf | (!is.na(children$MMFF) & children$MMFF == 1))))

# ---- Women 15-49 ----------------------------------------------------------------------------------------------------
cat("Women 15-49\n")
GROUPS_WOMEN <- grep("^PWMDDW", c("PWMDDWStapCer", "PWMDDWStapRoo", "PWMDDWPulse", "PWMDDWNuts", "PWMDDWDairy", "PWMDDWPrMeatO", "PWMDDWPrMeatF",
                                  "PWMDDWPrFish", "PWMDDWPrEgg", "PWMDDWVegOrg", "PWMDDWVegGre", "PWMDDWVegOth", "PWMDDWFruitOrg", "PWMDDWFruitOth",
                                  "PWMDDWSnf", "PWMDDWCond", "PWMDDWOth1", "PWMDDWInsects", "PWMDDWFatRpalm", "PWMDDWFatOth", "PWMDDWSnack",
                                  "PWMDDWSugarFood", "PWMDDWSugarBev"), value = TRUE)
women <- do.call(rbind, lapply(seq_len(nrow(ROUNDS)), function(i) {
  l <- link_round(ROUNDS[i, ], "woman"); rep <- l$rep; o <- l$out
  o$woman_no <- as.numeric(zap_labels(rep$HHSize1549F_MDDW_calc))
  o$MDDW_resp_age <- as.numeric(zap_labels(rep$MDDW_resp_age))
  for (v in GROUPS_WOMEN) o[[v]] <- by_label(rep[[v]], YESNO, v)
  o
}))
w <- women
gw <- cbind(
  grains = yes(w$PWMDDWStapCer) | yes(w$PWMDDWStapRoo) | yes(w$PWMDDWSnf),
  pulses = yes(w$PWMDDWPulse), nuts = yes(w$PWMDDWNuts), dairy = yes(w$PWMDDWDairy),
  flesh = yes(w$PWMDDWPrMeatO) | yes(w$PWMDDWPrMeatF) | yes(w$PWMDDWPrFish) | yes(w$PWMDDWInsects),
  eggs = yes(w$PWMDDWPrEgg), dglv = yes(w$PWMDDWVegGre),
  vita = yes(w$PWMDDWVegOrg) | yes(w$PWMDDWFruitOrg) | yes(w$PWMDDWFatRpalm),
  other_veg = yes(w$PWMDDWVegOth), other_fruit = yes(w$PWMDDWFruitOth))
answered_w <- !is.na(w$PWMDDWStapCer)
women$MDDW_groups <- ifelse(answered_w, rowSums(gw), NA)
women$MDDW <- ifelse(answered_w, as.numeric(rowSums(gw) >= 5), NA)

# ---- Labels and checks ----------------------------------------------------------------------------------------------
yn <- c("Non" = 0, "Oui" = 1, "Ne sait pas" = 888)
for (v in c("EverBreastF", "PCIYCBreastF", GROUPS_CHILD)) children[[v]] <- labelled(children[[v]], yn)
for (v in GROUPS_WOMEN) women[[v]] <- labelled(women[[v]], yn)
children$MAD_sex <- labelled(children$MAD_sex, c("Femme" = 0, "Homme" = 1), label = "Sex of the child")
children$MAD_resp_age <- ATTR(children$MAD_resp_age, "Age of the child in months")
for (v in c("MDD", "MMF", "MMFF", "MAD", "link_count_match")) children[[v]] <- labelled(children[[v]], c("No" = 0, "Yes" = 1))
for (v in c("MDDW", "link_count_match")) women[[v]] <- labelled(women[[v]], c("No" = 0, "Yes" = 1))
lab_common <- function(d, who) {
  attr(d$ID, "label") <- "Household ID, as in the merged file"; attr(d$ROUND, "label") <- "Survey round, as in the merged file"
  attr(d$form, "label") <- "Survey form (@_xform_id) of the household, recovered by pairing the repeat file's blocks with the forms"
  attr(d$link_count_match, "label") <- paste("The household has as many", who, "records as it reported")
  d
}
children <- lab_common(children, "child"); women <- lab_common(women, "woman")
attr(children$child_no, "label") <- "Number of the child in the household"; attr(women$woman_no, "label") <- "Number of the woman in the household"
attr(children$MDD_groups, "label") <- "Food groups eaten yesterday, of 8 (WHO 2021, breast milk included)"
attr(children$MDD, "label") <- "Minimum dietary diversity, 6-23 months (5 groups of 8 or more)"
attr(children$MMF, "label") <- "Minimum meal frequency, 6-23 months"
attr(children$MMFF, "label") <- "Minimum milk feeding frequency for children not breastfed (2 milk feeds or more)"
attr(children$MAD, "label") <- "Minimum acceptable diet, 6-23 months"
attr(women$MDDW_resp_age, "label") <- "Age of the woman in years"
attr(women$MDDW_groups, "label") <- "Food groups eaten yesterday, of 10 (FAO 2021)"
attr(women$MDDW, "label") <- "Minimum dietary diversity for women 15-49 (5 groups of 10 or more)"

stopifnot(!anyNA(children$ID), !anyNA(women$ID))
dup_c <- sum(duplicated(children[, c("ID", "ROUND", "child_no")])); dup_w <- sum(duplicated(women[, c("ID", "ROUND", "woman_no")]))
cat(sprintf("Children: %d rows (%d repeat a child number in the same household); women: %d rows (%d repeat)\n", nrow(children), dup_c, nrow(women), dup_w))

write_dta(children, file.path(DIR_MERGED, "WFP_Chad_diet_children_6-23m.dta"))
write_dta(women, file.path(DIR_MERGED, "WFP_Chad_diet_women_15-49.dta"))
pc <- function(v, by) round(100 * tapply(v, by, mean, na.rm = TRUE), 1)
print(data.frame(round = sort(unique(children$ROUND)), children = as.vector(table(children$ROUND)), MDD = pc(children$MDD, children$ROUND),
                 MMF = pc(children$MMF, children$ROUND), MAD = pc(children$MAD, children$ROUND),
                 women = as.vector(table(women$ROUND)), MDDW = pc(women$MDDW, women$ROUND)), row.names = FALSE)
