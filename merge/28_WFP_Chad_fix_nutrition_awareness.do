/*
Moves the nutrition awareness answers of the 2019 Annual, 2020 Annual and 2021 PDM from training to community
nutrition (issue "Nutrition awareness merged as training and capacity building"), after do-file 27.

  The workbook mapped "2.2.4 Sensibilisation nutritionnelle?" (2019 Annual: @2.2.4Sensibilisationnutritionnelle;
  2020 Annual and 2021 PDM: q224_sensibnut) to FormationRenfCapacite, training and capacity building. It is a
  nutrition item: in the 2020 PDM, nutrition awareness is part of the community nutrition question q17 ("Nutrition
  communautaire (FARN/E, GASPA, etc.), formation ou sensibilisation sur nutrition"), harmonised as FARNcommunaut, and
  from the 2021 Annual training is a question of its own ("Formation/renforcement de capacités"). Decision of
  27 November 2026: the answers go to FARNcommunaut; FormationRenfCapacite becomes missing in those rounds (not asked).
  The workbook now maps the question to FARNcommunaut too.

  Costs: these rounds ask about awareness only, not FARN rehabilitation, so they get no FARN cost (decision of
  27 November 2026): cost_farn_xaf stays missing and the cost totals are unchanged. The cost scripts read v5, where
  FARNcommunaut is empty in these rounds, so a rebuild of the costs gives the same result.

  The original answers stay in FormationRenfCapacite2, FormationRenfCapacite4 and FormationRenfCapacite5 (raw names
  kept); their labels now say where they are harmonised.

Only these values change: the do-file stops if anything else differs. The input file is read, not changed. The
output is a new file, saved without replace.
*/

clear all
version 16

global data "C:\Users\AHema\OneDrive - CGIAR\Desktop\2024\WFP\CBA - Chad\data"
global old_merged "WFP_Chad_2018-2023_20261126_v12.dta"
global new_merged "WFP_Chad_2018-2023_20261127_v13.dta"

use "$data\\$old_merged", clear
local n_merged = _N
local k_merged = c(k)
isid ID

* What the step expects: FARN not harmonised in these rounds and not costed.
assert missing(FARNcommunaut) if inlist(ROUND, 2, 4, 5)
assert missing(cost_farn_xaf) if inlist(ROUND, 2, 4, 5)
count if inlist(ROUND, 2, 4, 5) & !missing(FormationRenfCapacite)
local moved = r(N)

* The rest of the file must not change.
preserve
drop FARNcommunaut FormationRenfCapacite FormationRenfCapacite2 FormationRenfCapacite4 FormationRenfCapacite5 cost_farn_xaf
datasignature
local sig = r(datasignature)
restore

* The harmonised answers equal the original ones (Oui = 1).
foreach i in 2 4 5 {
	capture confirm string variable FormationRenfCapacite`i'
	if _rc == 0 assert (FormationRenfCapacite == 1) == (FormationRenfCapacite`i' == "Oui") if ROUND == `i' & !missing(FormationRenfCapacite) & FormationRenfCapacite`i' != ""
	else assert (FormationRenfCapacite == 1) == (FormationRenfCapacite`i' == 1) if ROUND == `i' & !missing(FormationRenfCapacite) & !missing(FormationRenfCapacite`i')
}

replace FARNcommunaut = FormationRenfCapacite if inlist(ROUND, 2, 4, 5)
replace FormationRenfCapacite = . if inlist(ROUND, 2, 4, 5)
count if inlist(ROUND, 2, 4, 5) & !missing(FARNcommunaut)
assert r(N) == `moved'

foreach i in 2 4 5 {
	local l : variable label FormationRenfCapacite`i'
	label variable FormationRenfCapacite`i' `"`l' (original answer; harmonised as FARNcommunaut from v13)"'
}
label variable cost_farn_xaf "FARN cost (XAF); missing in the 2019 Annual, 2020 Annual and 2021 PDM, where the item is nutrition awareness only (not costed)"

assert _N == `n_merged'
assert c(k) == `k_merged'
preserve
drop FARNcommunaut FormationRenfCapacite FormationRenfCapacite2 FormationRenfCapacite4 FormationRenfCapacite5 cost_farn_xaf
datasignature
assert r(datasignature) == "`sig'"
restore
tab ROUND FARNcommunaut, missing
tab ROUND FormationRenfCapacite, missing

notes: Nutrition awareness (2.2.4 Sensibilisation nutritionnelle) of the 2019 Annual, 2020 Annual and 2021 PDM moved from FormationRenfCapacite to FARNcommunaut, without a FARN cost, by 28_WFP_Chad_fix_nutrition_awareness.do.
save "$data\\$new_merged"
