# Deposit in IFPRI Dataverse

This folder holds the script that prepares the merged data for [IFPRI Dataverse](https://dataverse.harvard.edu/dataverse/IFPRI), following [IFPRI's guide to publishing data](https://rdm.ifpri.info/guide-to-publishing-data/). The script does not upload or publish anything.

```bash
Rscript deposit/prepare_dataverse_package.R     # from the repository's root, after app/prepare_app_data.R
```

It writes outside this repository, next to the merged file:

| Folder | Content | Share? |
|---|---|---|
| `dataverse_deposit/` | Data files by module, README, codebook, treatment of each variable, known issues, disclosure review | With IFPRI's Knowledge Management team, once ready |
| `dataverse_deposit_private/` | Link between household keys and original IDs, and submission notes | **Keep the key file private.** The notes are for the submission |

## What happens to the 773 columns

The script reads `WFP_Chad_2018-2023_20261130_v19.dta`: the merged file with the modules added in November 2026, the costs per household, the 29 workbook variables added back by step 24, the education, main activity and income source answers restored by step 25, the corrected label of `Montant` (step 27), the nutrition awareness answers moved to community nutrition (step 28), and the labelled answers kept by step 29 (food source "Other", main activity codes 15 to 19, and the raw 2021 Annual theft and death follow-ups, `*_raw`, in file 024), the 2019 Annual coping answers read on their analysts' scale (step 30), and the 2018 square-metre areas converted to hectares with the crop quantities that can be read as kg marked (step 31), the 46 girls' counts of 1,000 or more set to missing (step 32), and the Cadre Harmonisé phases linked by season (step 33, file 002; the former phase is `phase_class_v17`), and the 14 households of the 2021 PDM restored by step 34. Shocks, assets and livestock, livelihoods and agriculture (`merge/16_WFP_Chad_add_new_modules.do`) are published as files 012 to 015; expenditure, disability, education and migration (`merge/17_WFP_Chad_add_more_modules.do`) as files 016 to 019; protection and accountability, and debt (`merge/18_WFP_Chad_add_protection_debt.do`) as files 020 and 021; social cohesion and climate adaptation (`merge/19_WFP_Chad_add_cohesion_adaptation.do`) as files 022 and 023; shock impact and recovery, programme effects, markets and food shortage as files 024 to 027 (`merge/20_WFP_Chad_add_recovery_effects_markets.do`), whose other additions join the files of their module. The costs per household (`merge/21_WFP_Chad_add_costs.do`, built by the scripts of [`costs/`](../costs/README.md)) are file 028. Crop production and sales, and the sources of the food eaten (`merge/22_WFP_Chad_add_crops_food_sources.do`), are files 029 and 030. The respondent, savings and social capital questions added back by `merge/24_WFP_Chad_add_dropped_variables.do` are file 031; the other variables of that step join the files of their module. Nutrition (MAD, MDD-W) is not included: its link to households is now rebuilt (`merge/26_WFP_Chad_link_diet.R`, two person-level files), but it stays out of the release until reviewed. All columns are accounted for in `900_variable_treatment.csv`.

| Treatment | Columns | Why |
|---|---|---|
| Removed (18) | `Longitude`, `Latitude`, their precision, `village`, `DateDerniereAssist_other`; the five 2018 baseline areas as reported (`AgrArea...Reported`); the seven village cost totals (`cost_vill_*`) | Coordinates point to households; villages make most households unique; free text can hold names; the baseline areas mix units and reach millions (their hectare values are kept); village cost totals are unique to a village and year, so they would point to the village |
| Replaced (1) | `ID`, by the random `hh_key` | Direct identifier |
| Coarsened (115) | `SvyDate` and `DebutAssistance` to year and month; `HHHAge` and `RESPAge` to 10-year bands; `HHSize` at 15; composition counts at 10; livestock counts, TLU, areas and expenditure at their 99.5th percentile; months of own production at 12; shocks in 5 years at 10; migrants at 10; girls at school, now and in the past, at 5; crop areas, harvests, sales, post-harvest losses and crop sales income at their 99.5th percentile. Costs: the 15 community cost variables (transfer, capacity, asset types) replaced by the mean of the department, round and participation group; the four costs that grow with the number of children at their 99.5th percentile; the three totals recomputed from the published parts | The guide's rules, rare values that identify households, and impossible values. Community costs as merged single out the village for 65.2% of households with a cost; as published, for 1.3% |
| Kept as merged (635) | All others | |

The values are those of the merged file, including its known defects: see `902_known_issues.csv`. The script stops if an identifier reaches the package, or if a kept value differs from the merged file.

**The package is not cleared as anonymous.** Many households remain unique on combinations such as round, department, sex, age band and household size: see `910_disclosure_review.csv`. IFPRI's review may require coarser data.

## Scope of the release

The project brief (`Project brief.docx`, kept with the data) sets out two products. This script builds only the start of the second one:

| Product | Content | Status |
|---|---|---|
| Layer 1: round-level datasets | 10 cleaned, labelled, anonymized files with every variable collected in each round | Not started |
| Layer 2: extended harmonized dataset | The harmonized file, plus shocks, assets, livelihoods, agriculture and nutrition modules matched across rounds | Built except nutrition, with 19 modules and the costs per household |

The submission notes take the title, description and scope from the brief, and flag where the brief and the data differ: the brief lists 8 regions while the data hold 10, and it calls the data representative by region although the files hold no weights.

## Steps to publication

1. Get WFP's written permission to publish.
2. Decide whether to fix the known defects first.
3. Complete the metadata in `SUBMISSION_NOTES_for_IFPRI_KM.md`, add the questionnaires as PDF and choose a licence.
4. Send the package to IFPRI's Knowledge Management team (IFPRI-Data@cgiar.org). They review it and flag identifying information; any corrections are the researchers' responsibility.
