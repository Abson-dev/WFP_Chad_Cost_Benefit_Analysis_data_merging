/*
Links each survey to the Cadre Harmonisé analysis of its season (issue "Cadre Harmonisé phases from the wrong season"),
after do-file 32. Decision of 30 November 2026.

  Do-file 12 builds the key IP_var = year + exercise_code + department, with exercise_code 1 for surveys before October
  and 2 from October. Its comments assume code 1 is the March analysis (current March-May, projected June-August) and
  code 2 the November analysis (current October-December). In the Cadre Harmonisé workbook it is the reverse: the
  code 1 rows are the September-December analysis (current September-December, projected June-August of the next
  year) and the code 2 rows the January-May analysis (projected June-August of the same year). So the annual surveys
  (November-December) got the January-May situation of the same year, and the PDMs (July-August) the September-December
  situation after their fieldwork. The 2018 Baseline was linked to the January-May 2017 analysis.

  The link is now by season, with the same department code (adm2_ocha):
    - surveys in November-December (2018 Baseline and annual surveys): the current September-December analysis of the
      survey year;
    - surveys in July-August (PDMs): the June-August projection for the survey year, as flagged for use in the workbook
      (usethisperiod = Y): the March analysis, or its 2023 update (exercise_code 3) where it exists.
  Every Cadre Harmonisé column is replaced together; the phase of v17 is kept as phase_class_v17. The 35 households of
  the 2020 PDM without a department stay without a phase. 8,993 households change phase.

Only the Cadre Harmonisé columns change: the do-file stops if anything else differs. The input file is read, not
changed. The output is a new file, saved without replace.
*/

clear all
version 16

global data "C:\Users\AHema\OneDrive - CGIAR\Desktop\2024\WFP\CBA - Chad\data"
global old_merged "WFP_Chad_2018-2023_20261130_v17.dta"
global new_merged "WFP_Chad_2018-2023_20261130_v18.dta"
local chvars IP_var exercise_year exercise_code exercise_label adm0_name adm0_pcod2 adm1_name adm1_pcod2 adm2_name adm2_pcod2 chtype reference_code reference_label reference_year population phase_class phase1 phase2 phase3 phase4 phase5 phase35 p_phase1 p_phase2 p_phase3 p_phase35

* ---- The analyses, one per season, year and department ---------------------------------------------------------
import excel "$data\cadre_harmonise_caf_ipc_mar24_final_ver-2.xlsx", sheet("Sheet1") firstrow clear
keep if adm0_pcod2 == "TD" & adm2_pcod2 != "" & reference_year <= 2023
generate season = ""
replace season = "SepDec" if chtype == "current" & reference_label == "Sep-Dec"
replace season = "JunAug" if chtype == "projected" & reference_label == "Jun-Aug" & usethisperiod == "Y"
keep if season != ""
bysort season reference_year adm2_pcod2 (exercise_code): keep if _n == _N
isid season reference_year adm2_pcod2
generate p_phase1 = phase1 / population
generate p_phase2 = phase2 / population
generate p_phase3 = phase3 / population
generate p_phase35 = phase35 / population
generate link_year = reference_year
generate adm2_ocha = adm2_pcod2
generate IP_var = string(exercise_year) + string(exercise_code) + adm2_pcod2
keep season link_year adm2_ocha `chvars'
tempfile ch
save `ch'

* ---- The merged file ----------------------------------------------------------------------------------------------
use "$data\\$old_merged", clear
local n_merged = _N
local k_merged = c(k)
isid ID
capture confirm variable phase_class_v17, exact
assert _rc != 0

preserve
drop `chvars'
datasignature
local sig = r(datasignature)
restore

assert inlist(SvyMonth, 7, 8, 11, 12)
assert inrange(YEAR, 2018, 2023)
generate season = cond(SvyMonth >= 10, "SepDec", "JunAug")
generate link_year = YEAR
clonevar phase_class_v17 = phase_class
label variable phase_class_v17 "Cadre Harmonisé phase as linked before do-file 33 (wrong season)"
drop `chvars'
* merge sorts the file: keep the households' order to restore it.
generate long _order = _n
merge m:1 season link_year adm2_ocha using `ch', keep(master match)
assert _merge == 3 if adm2_ocha != ""
assert _merge == 1 if adm2_ocha == ""
count if _merge == 1
assert r(N) == 35
drop _merge season link_year
sort _order
assert _order == _n
drop _order

label variable IP_var "Key of the Cadre Harmonisé link: analysis year, exercise code and department"
label variable phase_class "Cadre Harmonisé phase of the department for the survey season (do-file 33)"
label variable reference_label "Period the phase describes: Sep-Dec (current) for Nov-Dec surveys, Jun-Aug (projected) for Jul-Aug surveys"
order `chvars', after(Latitude_precision)
order phase_class_v17, after(p_phase35)

quietly count if phase_class != phase_class_v17 & !missing(phase_class)
display "Households whose phase changes: " r(N)
assert r(N) == 8993
tab ROUND reference_label, missing
tab ROUND phase_class, row nofreq

assert _N == `n_merged'
assert c(k) == `k_merged' + 1
isid ID
preserve
drop `chvars' phase_class_v17
datasignature
assert r(datasignature) == "`sig'"
restore

notes: Cadre Harmonisé link by season (Sep-Dec current analysis for Nov-Dec surveys, Jun-Aug projection for Jul-Aug surveys) by 33_WFP_Chad_fix_cadre_harmonise_link.do; the former phase kept as phase_class_v17.
save "$data\\$new_merged"
