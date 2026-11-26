/*
Corrects the variable label of Montant (issue "Montant has the wrong label"), after do-file 25:
  Do-file 13 labelled it "Estimated amount from primary income source", but its source in the three rounds that ask it
  (2019 Annual: CashQuelmontantenfrancCFAvotremenageareculorsdeladernieredistrib; 2020 Annual and 2021 PDM:
  q71_2montant) is the question "Cash: Quel montant (en franc CFA) votre ménage a reçu lors de la dernière
  distribution?", the cash received at the last distribution. Do-file 13 now writes the right label too.

Only the label changes: the do-file stops if the rows, the columns or any value differ. The input file is read, not
changed. The output is a new file, saved without replace.
*/

clear all
version 16

global data "C:\Users\AHema\OneDrive - CGIAR\Desktop\2024\WFP\CBA - Chad\data"
global old_merged "WFP_Chad_2018-2023_20261116_v11.dta"
global new_merged "WFP_Chad_2018-2023_20261126_v12.dta"

use "$data\\$old_merged", clear
local n_merged = _N
local k_merged = c(k)
isid ID
datasignature
local sig = r(datasignature)

* Asked in the 2019 Annual, 2020 Annual and 2021 PDM only.
assert missing(Montant) if !inlist(ROUND, 2, 4, 5)
lab var Montant "Cash received at the last distribution (FCFA)"

assert _N == `n_merged'
assert c(k) == `k_merged'
datasignature
assert r(datasignature) == "`sig'"
describe Montant
tab ROUND if !missing(Montant)

notes: Label of Montant corrected to the cash received at the last distribution (the source question in the 2019 Annual, 2020 Annual and 2021 PDM), by 27_WFP_Chad_fix_montant_label.do. Values unchanged.
save "$data\\$new_merged"
