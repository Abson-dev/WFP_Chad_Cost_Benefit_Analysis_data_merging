/*
Reads the 2019 Annual coping (LCS) answers on the right scale (issue "Unlabelled coping codes"), after do-file 29.

  The 2019 Annual file has no value labels for its coping questions (5.2.01 to 5.2.10). Rmd 05 read its codes as
  1 No need, 2 Already exhausted, 3 Yes, 4 Not applicable, and the merged file kept them unchanged. The analysts'
  own variables in the same raw file (Coping21 to Coping43, StratStress/StratCrise/StratUrg) count raw codes 1 and 3
  as a strategy used, and 2 and 4 as not used, for all nine strategies, household by household. That is the scale
  of the 2020 Annual and 2021 PDM, whose labels read 1 Oui, 2 No need, 3 Already exhausted, 4 Not applicable.
  Decision of 27 November 2026: the 2019 Annual is read on that scale. On the merged scale (1 No need,
  2 Already exhausted, 3 Yes, 4 Not applicable): raw 1 -> 3, 2 -> 1, 3 -> 2, 4 -> 4.

  The stress, crisis and emergency indicators and the maximum coping category are recomputed for the 2019 Annual
  with the rules of do-files 12 and 23. Emergency coping becomes 14.6% (the analysts' figure), not 23.6%.
  Still to confirm with the 2019 questionnaire which of 1 and 3 is Yes and which is already exhausted: both count as
  a strategy used, so the indicators do not depend on it.

Only the 2019 Annual coping answers and indicators change: the do-file stops if anything else differs. The input
file is read, not changed. The output is a new file, saved without replace.
*/

clear all
version 16

global data "C:\Users\AHema\OneDrive - CGIAR\Desktop\2024\WFP\CBA - Chad\data"
global old_merged "WFP_Chad_2018-2023_20261127_v14.dta"
global new_merged "WFP_Chad_2018-2023_20261127_v15.dta"
local lcs LhCSIStress1 LhCSIStress2 LhCSIStress3 LhCSIStress4 LhCSICrisis1 LhCSICrisis2 LhCSICrisis3 LhCSIEmergency1 LhCSIEmergency2 LhCSIEmergency3
local scores stress_coping_FS crisis_coping_FS emergency_coping_FS Max_coping_behaviourFS

use "$data\\$old_merged", clear
local n_merged = _N
local k_merged = c(k)
isid ID

* The rest of the file must not change, nor the coping of the other rounds.
preserve
drop `lcs' `scores'
datasignature
local sig = r(datasignature)
restore
foreach v in `lcs' `scores' {
	clonevar _old_`v' = `v'
}

* What the step expects: the 2019 codes as merged (1 to 4), and the scores of the old reading.
foreach v of local lcs {
	assert inrange(`v', 1, 4) if ROUND == 2
}
count if ROUND == 2 & Max_coping_behaviourFS == 4
assert r(N) == 183

foreach v of local lcs {
	replace `v' = cond(`v' == 1, 3, cond(`v' == 2, 1, cond(`v' == 3, 2, `v'))) if ROUND == 2
}

* Same rules as do-files 12 and 23, for the 2019 Annual only.
replace stress_coping_FS = (LhCSIStress1==2 | LhCSIStress1==3) | (LhCSIStress2==2 | LhCSIStress2==3) | (LhCSIStress3==2 | LhCSIStress3==3) | (LhCSIStress4==2 | LhCSIStress4==3) if ROUND == 2
replace crisis_coping_FS = (LhCSICrisis1==2 | LhCSICrisis1==3) | (LhCSICrisis2==2 | LhCSICrisis2==3) | (LhCSICrisis3==2 | LhCSICrisis3==3) if ROUND == 2
replace emergency_coping_FS = (LhCSIEmergency1==2 | LhCSIEmergency1==3) | (LhCSIEmergency2==2 | LhCSIEmergency2==3) | (LhCSIEmergency3==2 | LhCSIEmergency3==3) if ROUND == 2
egen _nonmiss = rownonmiss(`lcs')
replace Max_coping_behaviourFS = cond(_nonmiss > 0, 1, .) if ROUND == 2
replace Max_coping_behaviourFS = 2 if stress_coping_FS == 1 & ROUND == 2
replace Max_coping_behaviourFS = 3 if crisis_coping_FS == 1 & ROUND == 2
replace Max_coping_behaviourFS = 4 if emergency_coping_FS == 1 & ROUND == 2
drop _nonmiss

* The other rounds keep their coping answers and indicators.
foreach v in `lcs' `scores' {
	assert `v' == _old_`v' if ROUND != 2
	drop _old_`v'
}
count if ROUND == 2 & Max_coping_behaviourFS == 4
assert r(N) == 113
display _n "Maximum coping category, 2019 Annual, corrected"
tab Max_coping_behaviourFS if ROUND == 2

assert _N == `n_merged'
assert c(k) == `k_merged'
isid ID
preserve
drop `lcs' `scores'
datasignature
assert r(datasignature) == "`sig'"
restore

notes: 2019 Annual coping answers read on the 1 Yes / 2 No need / 3 Already exhausted / 4 Not applicable scale, as the analysts' variables of the raw file count them, and the coping indicators of that round recomputed, by 30_WFP_Chad_fix_coping_2019.do.
save "$data\\$new_merged"
