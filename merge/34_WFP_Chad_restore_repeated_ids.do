/*
Adds the 14 households of the 2021 PDM that do-file 12 dropped as duplicates (issue "Households with a repeated ID
dropped"), after do-file 33. Decision of 30 November 2026.

  The 2021 PDM ID is CONCAT(village, enumerator, household number, department); the raw file gives 13 IDs to two
  households (three for one ID), with different heads and sizes. Do-file 12 kept the first row of each. The restored
  households keep the raw ID with "_2" or "_3" added, in the order of the raw file.

  Their rows come from merge/34_WFP_Chad_restore_repeated_ids.R, which reruns do-files 12 to 33 on copies of the
  inputs where these IDs are unique, and stops unless the rerun gives the merged file's 17,255 households unchanged.
  So the 14 rows went through every step, as the other households did.

The households of the merged file do not change: the do-file stops otherwise. The input file is read, not changed.
The output is a new file, saved without replace.
*/

clear all
version 16

global modules "C:\Users\AHema\OneDrive - CGIAR\Desktop\WFP Resilience dataset\data\output_data\Chad"
global data "C:\Users\AHema\OneDrive - CGIAR\Desktop\2024\WFP\CBA - Chad\data"
global old_merged "WFP_Chad_2018-2023_20261130_v18.dta"
global new_merged "WFP_Chad_2018-2023_20261130_v19.dta"

use "$modules\WFP_Chad_restored_households.dta", clear
assert _N == 14
assert ROUND == 5
assert regexm(ID, "_[23]$")
isid ID
tempfile restored
save `restored'

use "$data\\$old_merged", clear
local n_merged = _N
local k_merged = c(k)
isid ID
tempfile before
save `before'
generate long _order = _n
* The restored households' columns must be those of the merged file.
preserve
use `restored', clear
local k_restored = c(k)
restore
assert `k_restored' == `k_merged'

append using `restored'
assert _N == `n_merged' + 14
assert c(k) == `k_merged' + 1
isid ID

* The households of the merged file are unchanged and keep their order; the restored ones come last.
assert _order == _n if !missing(_order)
* Values compared with cf: the longer restored IDs widen the ID's storage type, which a datasignature would count.
preserve
keep if !missing(_order)
drop _order
cf _all using `before', all
restore
drop _order
count if ROUND == 5
assert r(N) == 800

notes: 14 households of the 2021 PDM with a repeated ID (dropped as duplicates by do-file 12) added by 34_WFP_Chad_restore_repeated_ids.R and .do, with the ID suffix _2 or _3.
save "$data\\$new_merged"
