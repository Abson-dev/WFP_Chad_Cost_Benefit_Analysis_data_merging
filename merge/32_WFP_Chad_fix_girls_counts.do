/*
Sets to missing the girls' education counts of 1,000 or more (issue "Money amounts entered as numbers of girls"),
after do-file 31. Decision of 30 November 2026.

  The counts of girls at school (EduGirlsPrimary, EduGirlsSecondary), of girls supported by the girls' education
  programme (EduGirlsPrimarySupported, EduGirlsSecondarySupported) and of girls supported in the past
  (EduGirlsSupportedPast) hold 46 values of 1,000 to 30,000 in the 2021 Annual to 2023 Annual, in households of 4 to
  13 members with 0 to 2 girls at school. They are round numbers (1,000, 1,500, 2,000, 3,000, 10,000, 20,000, 30,000),
  apparently money amounts (FCFA) typed in a count.

  Checked before the change (30 November 2026): for these five variables, every household's merged value equals its
  raw answer in the five rounds (Nbfillesprimaires, Nbfillesecondaires, Nbprimairesaccomp, Nbsecondaireaccomp,
  NbPrimSecAccomp), so the 46 values come from the raw files, not from the merging. The raw files keep them.
  The other sources confirm they cannot be counts, but cannot replace them: the household composition gives these
  households 0 to 4 girls aged 5 to 14 and 0 to 7 women aged 15 to 49, and the women's diet file (MDD-W, 40 of the 46)
  lists one girl aged 15 to 19 in one household. MAD covers children of 6 to 23 months only. No source counts the girls
  supported, so the values stay missing rather than imputed.

  Supported counts that exceed the number of girls at school by 1 to 6 (242 households) are kept as reported: they
  can be real, for example supported girls outside the 9 to 15 age range of the primary school count.

Only these 46 values change: the do-file stops if anything else differs. The input file is read, not changed. The
output is a new file, saved without replace.
*/

clear all
version 16

global data "C:\Users\AHema\OneDrive - CGIAR\Desktop\2024\WFP\CBA - Chad\data"
global old_merged "WFP_Chad_2018-2023_20261129_v16.dta"
global new_merged "WFP_Chad_2018-2023_20261130_v17.dta"
local girls EduGirlsPrimary EduGirlsSecondary EduGirlsPrimarySupported EduGirlsSecondarySupported EduGirlsSupportedPast

use "$data\\$old_merged", clear
local n_merged = _N
local k_merged = c(k)
isid ID

preserve
drop `girls'
datasignature
local sig = r(datasignature)
restore

local total = 0
foreach v of local girls {
	assert inrange(ROUND, 6, 10) if `v' >= 1000 & !missing(`v')
	quietly count if `v' >= 1000 & !missing(`v')
	display "`v': " r(N) " values of 1,000 or more set to missing"
	local total = `total' + r(N)
	replace `v' = . if `v' >= 1000 & !missing(`v')
	assert `v' <= 30 if !missing(`v')
	local l : variable label `v'
	label variable `v' `"`l' (values of 1,000 or more set to missing)"'
}
assert `total' == 46

assert _N == `n_merged'
assert c(k) == `k_merged'
isid ID
preserve
drop `girls'
datasignature
assert r(datasignature) == "`sig'"
restore

notes: 46 girls' education counts of 1,000 or more (money amounts typed in a count, as in the raw files) set to missing by 32_WFP_Chad_fix_girls_counts.do.
save "$data\\$new_merged"
