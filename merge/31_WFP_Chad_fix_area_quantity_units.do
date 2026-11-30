/*
Farm area and crop quantity units (issues "Farm areas have no unit in 2022 and 2023, mixed units in 2018" and "Crop
quantity units are unreliable"), after do-file 30. Decisions of 29 November 2026.

  Farm areas, 2018 Baseline. Each area has its own unit (1 Hectare, 2 Square metres, 3 Corde); Rmd 19 keeps an area in
  the hectare variables (AgrArea*) only where its unit is hectares. The square-metre answers are of two kinds: 44% of
  the cultivated areas are 100 or more (5,400, 10,800...), true square metres of about half a hectare to a hectare;
  the others are 1 to 7, which look like hectares given the wrong unit. Answers in square metres of 100 or more are
  converted (divided by 10,000) into the hectare variables. Smaller square-metre answers and cordes (no agreed size in
  Chad; the data suggest about half a hectare) stay out of them. AgrArea*Reported and AgrArea*Unit are unchanged.

  Crop quantities, 2021 Annual to 2023 Annual. Quantities and unit codes are kept as reported. CrpHarvestUnitKg and
  CrpSoldUnitKg say whether the quantities can be read as kg:
    1 = recorded in kg;
    2 = recorded under another code but read as kg: the 2023 PDM codes "Tonnes" (3) and "Grams" (4), whose quantities
        (median 250 to 300) and millet yields (150 to 375 per hectare) match the kg answers and would be impossible in
        tonnes or grams; and the three 2022 Annual codes, which carry the labels of an area unit (71 to 73) and whose
        quantities and yields (median 200 kg per hectare of millet) match the kg answers;
    0 = another unit: bundles, other, the unlabelled 2021 Annual code (median quantity 2, millet yield 2 per hectare:
        probably 100 kg sacks), and the 2023 Annual tonnes and grams (5 households, too few to judge).
  Some 2022 Annual answers (13% to 17%, against 4% to 6% in kg elsewhere) are below 10, so a minority there may be in
  another unit.

Only these values change: the do-file stops if anything else differs. The input file is read, not changed. The
output is a new file, saved without replace.
*/

clear all
version 16

global data "C:\Users\AHema\OneDrive - CGIAR\Desktop\2024\WFP\CBA - Chad\data"
global old_merged "WFP_Chad_2018-2023_20261127_v15.dta"
global new_merged "WFP_Chad_2018-2023_20261129_v16.dta"
local areas AgrAreaCultivated AgrAreaFoodCrops AgrAreaCashCrops AgrAreaGardening AgrAreaOwned

use "$data\\$old_merged", clear
local n_merged = _N
local k_merged = c(k)
isid ID
foreach v in CrpHarvestUnitKg CrpSoldUnitKg {
	capture confirm variable `v', exact
	assert _rc != 0
}

preserve
drop `areas'
datasignature
local sig = r(datasignature)
restore

* ---- Farm areas, 2018 Baseline: square metres of 100 or more into hectares ----------------------------------
foreach a of local areas {
	assert missing(`a') if ROUND == 1 & `a'Unit == 2 & `a'Reported >= 100 & !missing(`a'Reported)
	quietly count if ROUND == 1 & `a'Unit == 2 & `a'Reported >= 100 & !missing(`a'Reported)
	display "`a': " r(N) " square-metre answers converted"
	replace `a' = `a'Reported / 10000 if ROUND == 1 & `a'Unit == 2 & `a'Reported >= 100 & !missing(`a'Reported)
	local l : variable label `a'
	label variable `a' `"`l'; 2018: hectares, and square metres of 100 or more converted"'
}

* ---- Crop quantities: can they be read as kg? -----------------------------------------------------------------
label define unit_kg 0 "Another unit" 1 "Recorded in kg" 2 "Recorded under another code, read as kg"
foreach s in Harvest Sold {
	assert missing(Crp`s'Unit) if !inlist(ROUND, 6, 8, 9, 10)
	generate byte Crp`s'UnitKg = .
	replace Crp`s'UnitKg = 0 if !missing(Crp`s'Unit)
	replace Crp`s'UnitKg = 1 if Crp`s'Unit == 1
	replace Crp`s'UnitKg = 2 if (ROUND == 9 & inlist(Crp`s'Unit, 3, 4)) | (ROUND == 8 & inlist(Crp`s'Unit, 71, 72, 73))
	label values Crp`s'UnitKg unit_kg
	order Crp`s'UnitKg, after(Crp`s'Unit)
	tab ROUND Crp`s'UnitKg, missing
}
label variable CrpHarvestUnitKg "Harvested quantities can be read as kg (inferred for some codes, do-file 31)"
label variable CrpSoldUnitKg "Sold quantities can be read as kg (inferred for some codes, do-file 31)"

assert _N == `n_merged'
assert c(k) == `k_merged' + 2
isid ID
preserve
drop `areas' CrpHarvestUnitKg CrpSoldUnitKg
datasignature
assert r(datasignature) == "`sig'"
restore
foreach a of local areas {
	summarize `a' if ROUND == 1, detail
}

notes: 2018 farm areas in square metres of 100 or more converted to hectares, and CrpHarvestUnitKg and CrpSoldUnitKg added, by 31_WFP_Chad_fix_area_quantity_units.do.
save "$data\\$new_merged"
