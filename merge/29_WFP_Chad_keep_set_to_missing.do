/*
Keeps the labelled answers that the harmonisation set to missing (decision of 27 November 2026: "Autre à préciser"
and the other answers listed on the dashboard's "Set to missing" sheet are not set to missing), after do-file 28:
  - Food sources, 2018 Baseline: "Autre à préciser" becomes code 11 "Other (to be specified)" in the nine FCS*SRf.
  - HHHMainActivity: 2018 Baseline "Pas autre" kept as code 15; the 2019 Annual, 2020 Annual and 2021 PDM answers
    "Agriculture", "Elevage", "Agriculture-Elevage" and "Petit commerce" get the new codes 16 to 19 (purpose or type
    not stated). HHHMainActivityGroup gets group 10 "Pas d'autre activité" for "Pas autre".
  - Shocks, 2021 Annual: ShkImpFood_Theft, ShkRecNow_Theft, ShkRec1y_Theft and ShkRec1y_Death keep only the answers
    of households with the shock; their raw columns, answered by every household, are added unchanged as
    ShkImpFood_Theft_raw, ShkRecNow_Theft_raw, ShkRec1y_Theft_raw and ShkRec1y_Death_raw.

The answers come from merge/29_WFP_Chad_keep_set_to_missing.R. Only missing values are filled in: every answer the
merged file already has must be rebuilt identically, and the rest of the file must not change, or the do-file stops.
The input file is read, not changed. The output is a new file, saved without replace.
*/

clear all
version 16

global modules "C:\Users\AHema\OneDrive - CGIAR\Desktop\WFP Resilience dataset\data\output_data\Chad"
global data "C:\Users\AHema\OneDrive - CGIAR\Desktop\2024\WFP\CBA - Chad\data"
global old_merged "WFP_Chad_2018-2023_20261127_v13.dta"
global new_merged "WFP_Chad_2018-2023_20261127_v14.dta"
local fcs FCSStapSRf FCSPulseSRf FCSDairySRf FCSPrSRf FCSVegSRf FCSFruitSRf FCSFatSRf FCSSugarSRf FCSCondSRf
local shk ShkImpFood_Theft ShkRecNow_Theft ShkRec1y_Theft ShkRec1y_Death

use "$modules\WFP_Chad_keep_set_to_missing.dta", clear
isid ID
tempfile fix
save `fix'

use "$data\\$old_merged", clear
local n_merged = _N
local k_merged = c(k)
isid ID
foreach v of local shk {
	capture confirm variable `v'_raw, exact
	assert _rc != 0
}

* The rest of the file must not change.
preserve
drop `fcs' HHHMainActivity HHHMainActivityGroup
datasignature
local sig = r(datasignature)
restore

merge 1:1 ID using `fix'
assert _merge == 3
drop _merge

* Existing answers are rebuilt identically; only missing ones are filled in.
foreach v in `fcs' HHHMainActivity HHHMainActivityGroup {
	* The food sources are rebuilt for the 2018 Baseline, the main activity for the four rounds that ask it.
	local rounds "1, 2, 4, 5"
	if strpos("`fcs'", "`v'") local rounds "1"
	assert `v' == `v'_fix if !missing(`v') & inlist(ROUND, `rounds')
	assert missing(`v'_fix) if !inlist(ROUND, `rounds')
	quietly count if missing(`v') & !missing(`v'_fix)
	display "`v': " r(N) " answers kept"
	replace `v' = `v'_fix if missing(`v')
	drop `v'_fix
}
foreach v of local fcs {
	assert inrange(`v', 1, 10) if ROUND != 1 & !missing(`v')
	local lab : value label `v'
	label define `lab' 11 "Other (to be specified)", modify
}
local lab : value label HHHMainActivity
label define `lab' 15 "Pas d'autre activité (Pas autre)" 16 "Agriculture (but non précisé)" 17 "Élevage (but non précisé)" ///
	18 "Agriculture et élevage (but non précisé)" 19 "Petit commerce (type non précisé)", modify
local lab : value label HHHMainActivityGroup
label define `lab' 10 "Pas d'autre activité", modify
assert inrange(HHHMainActivity, 1, 19) | missing(HHHMainActivity)
assert inrange(HHHMainActivityGroup, 1, 10) | missing(HHHMainActivityGroup)

* The raw shock answers: 2021 Annual only, and equal to the harmonised answer where the household had the shock.
foreach v of local shk {
	assert missing(`v'_raw) if ROUND != 6
	assert `v'_raw == `v' if ROUND == 6 & !missing(`v') & `v' != 888
	order `v'_raw, after(`v')
}

assert _N == `n_merged'
assert c(k) == `k_merged' + 4
isid ID
preserve
drop `fcs' HHHMainActivity HHHMainActivityGroup *_raw
datasignature
assert r(datasignature) == "`sig'"
restore
tab ROUND HHHMainActivity, missing
tab ROUND HHHMainActivityGroup, missing
tab ROUND FCSStapSRf, missing

notes: Labelled answers set to missing by the harmonisation kept by 29_WFP_Chad_keep_set_to_missing.R and .do: 2018 food sources "Autre à préciser" (code 11), main activity "Pas autre" (15) and the 2019-2021 answers without a detailed category (16 to 19), and the raw 2021 Annual theft and death follow-ups (*_raw).
save "$data\\$new_merged"
