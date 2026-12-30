# AdoptionPrivateLandTenure_MexicoState

This repository contains the data-cleaning pipeline, analysis code, and manuscript for a study of full private land ownership (*dominio pleno*) adoption among agrarian nuclei (ejidos and agrarian communities) in the State of Mexico. Mexico's 1992 agrarian reform allowed ejidatarios holding individual parcels within communal land to convert that land to full private ownership, but adoption was uneven across the state's municipalities. This project builds a municipio-level dataset from Mexican census and administrative sources and tests which municipal characteristics predict adoption, using a binomial/quasibinomial regression framework.

The manuscript is included in this repository (`Manuscript.docx`).

## Table of Contents

- [Installation](#installation)
- [Repository Structure](#repository-structure)
- [Required External Data (Not Included)](#required-external-data-not-included)
- [Reproducing the Analysis](#reproducing-the-analysis)
- [Script Reference](#script-reference)
- [Variable Tracker](#variable-tracker)
- [Key Outputs](#key-outputs)
- [References](#references)
- [Contact / Support](#contact--support)

## Installation

R (4.x recommended) is required, along with the following packages:

```r
install.packages(c(
  "readxl", "writexl", "openxlsx", "dplyr", "tidyr", "tibble", "purrr",
  "stringr", "stringi", "janitor", "tidyverse",
  "sf", "terra", "exactextractr", "elevatr", "tidygeocoder",
  "ggplot2", "scales", "car", "pdftools", "httr", "jsonlite"
))
```

Not every script needs every package above — `sf`/`terra`/`exactextractr`/`elevatr` are only needed for the spatial scripts (boundaries, ruggedness, precipitation, maps), and `pdftools` only for the scripts that extract text from scanned census PDFs.

## Repository Structure

```
.
├── Datasets/           # Raw and cleaned source data, organized by source
│   ├── MasterDataset.xlsx       # The final municipio-level dataset (DataRaw + DataClean sheets)
│   ├── Tracker.xlsx              # Variable-by-variable provenance tracker (see below)
│   ├── censopobyviv1990/         # 1990 Population & Housing Census (INEGI)
│   ├── censoejidal1991_RD/       # 1991 VII Censo Ejidal (raw scans + digitized/cleaned tables)
│   ├── censoejidal2007/          # 2007 Censo Ejidal (CAE)
│   ├── censoejidal1991/          # 1991 ejido/comunidad counts by municipio
│   ├── ITER1990-2000/            # INEGI municipal catalog, coordinates, driving/population data
│   ├── MuniBoundaries/           # Municipal boundary shapefiles (raw + the 1990-basis merge used throughout)
│   └── Precipitation/            # Derived precipitation-variability table (raw rasters excluded, see below)
├── Scripts/             # All R code, in rough pipeline order (see Script Reference)
├── Analysis/            # Generated analysis outputs
│   ├── Maps/                     # Choropleth maps (Create_Maps.R)
│   ├── Correlation/               # Correlation matrix of DataRaw variables
│   ├── Tables/                    # Regression summary + full results tables
│   └── VarDistribution/           # Per-variable distribution diagnostics
├── Manuscript.docx
└── README.md
```

## Required External Data (Not Included)

`Calculate_PrecipVariability.R` computes municipio-level precipitation-variability statistics from a gridded monthly precipitation raster dataset. That raw raster collection is **not included in this repository** — at roughly 9 GB, it is far too large for GitHub. Only its *output*, `Datasets/Precipitation/PrecipVariability_FINAL.xlsx`, is included, and that file is already incorporated into `MasterDataset.xlsx`.

If you need to reproduce this step from scratch: obtain a gridded historical monthly precipitation dataset covering central Mexico (1952–2020), place it under `Datasets/Precipitation/`, and update the `precip_dir` path at the top of `Calculate_PrecipVariability.R` to point to it. Otherwise, every other script in the pipeline runs end-to-end from what's already in this repository.

## Reproducing the Analysis

All scripts use paths relative to the repository root, so **set your R working directory (or RStudio Project root) to the top level of this repository** before sourcing any script, e.g.:

```r
setwd("/path/to/AdoptionPrivateLandTenure_MexicoState")
```

Every script's output already exists in this repository (checked in), so you don't need to re-run the pipeline to use `MasterDataset.xlsx` or the analysis outputs. To regenerate everything from the raw/digitized sources, run the scripts in `Scripts/` in roughly this order:

1. **Digitize/Parse** raw census scans into clean tables: `Digitize_EdoMex_p13-p14.R`, `Digitize_CensoEjidal1991-RD_Cuadro1A.R`, `Digitize_CensoEjidal1991-RD_Cuadro1B.R`, `Digitize_CensoEjidal1991-RD_Cuadro2AB.R`, `Parse_Cuadro22.R`, `Parse_Cuadro23A.R`, `Parse_Cuadro23B.R`, `Parse_NucleosAgrarios_PartA.R`, `Parse_CabecerasMunicipales.R`
2. **Clean** each raw source into a municipio-level table: `Clean_CensoPobViv1990.R`, `Clean_CensoEjidal1991-RD.R`, `Clean_CensoEjidal2007.R`, `Clean_ITER1900-2000.R`
3. **Calculate** derived variables: `BuildOrganizacionFinal.R`, `Calculate_IrrigationShare.R`, `Calculate_DrivingDist.R`, `Calculate_EuclideanDistance.R`, `Calculate_PopGrowth_1980_1990.R`, `Merge_MuniBoundaries_1990.R`, `Calculate_Ruggedness.R`, `Calculate_PrecipVariability.R`
4. **Build** the master dataset: `BuildMasterDataset.R` (reads every `*_FINAL.xlsx` table above and writes `Datasets/MasterDataset.xlsx`)
5. **Analyze**: `models_main.R`, `Calculate_CorrelationMatrix.R`, `Calculate_DistributionDiagnostics.R`, `Calculate_EjidoComunidadTerritory_DominioPleno.R`, `Create_Maps.R`

Step 4 is driven entirely by the `source_vars` list at the top of `BuildMasterDataset.R` — to add or drop a variable from the master dataset, edit that list; nothing else in the script needs to change.

## Script Reference

| Script | Produces | Notes |
|---|---|---|
| `Digitize_EdoMex_p13-p14.R` | `censoejidal1991/EdoMex_p13-p14_ejidos.xlsx` | Manual transcription of 1991 ejido/comunidad counts by municipio |
| `Digitize_CensoEjidal1991-RD_Cuadro1A.R` / `Cuadro1B.R` | `censoejidal1991_RD/Clean/CensoEjidal1991-RD-Cuadro1A/1B.xlsx` | PDF text extraction from the 1991 Censo Ejidal results tables |
| `Digitize_CensoEjidal1991-RD_Cuadro2AB.R` | `censoejidal1991_RD/Clean/Cuadro2AB_digitized.xlsx` | Irrigation/cultivated-land tables |
| `Parse_Cuadro22.R` / `Parse_Cuadro23A.R` / `Parse_Cuadro23B.R` | `censoejidal1991_RD/Clean/Cuadro22/23A/23B_digitized.xlsx` | Producer-organization tables (used by `BuildOrganizacionFinal.R`) |
| `Parse_NucleosAgrarios_PartA.R` | `censoejidal2007/TabuladosBasicos/NucleosAgrarios_Cuadro2.1.1_digitized.xlsx` | Fills missing nuclei counts in the 2007 census |
| `Parse_CabecerasMunicipales.R` | `ITER1990-2000/CabecerasMunicipales_digitized.xlsx` | Municipal seat names/coordinates |
| `Clean_CensoPobViv1990.R` | `censopobyviv1990/CPyV90_Mex_Municipal_Indicators_FINAL.xlsx` | Migration, language, literacy, population shares |
| `Clean_CensoEjidal1991-RD.R` | `censoejidal1991_RD/Clean/CensoEjidal1991-RD-FINAL.xlsx` | 1991 ejido size, parcelization, land area |
| `Clean_CensoEjidal2007.R` | `censoejidal2007/EdoMX_CensoEjidal2007_FINAL.xlsx` | 2007 PROCEDE certification and *dominio pleno* adoption (the paper's response variable) |
| `Clean_ITER1900-2000.R` | `ITER1990-2000/ITER_EDOMEX_LONGLAT_FINAL.xlsx` | Municipal-seat coordinates and altitude |
| `BuildOrganizacionFinal.R` | `censoejidal1991_RD/Clean/Organizacion_FINAL.xlsx` | Producer-cooperation measures |
| `Calculate_IrrigationShare.R` | `censoejidal1991_RD/Clean/IrrigationShare_FINAL.xlsx` | Irrigated/cultivated land shares |
| `Calculate_DrivingDist.R` | `ITER1990-2000/DrivingDist_FINAL.xlsx` | Driving distance to Mexico City (OSRM) |
| `Calculate_EuclideanDistance.R` | `ITER1990-2000/EuclideanDistance_FINAL.xlsx` | Straight-line distance to the Mexico City Zócalo |
| `Calculate_PopGrowth_1980_1990.R` | `ITER1990-2000/PopGrowth_FINAL.xlsx` | 1980–1990 population growth |
| `Merge_MuniBoundaries_1990.R` | `MuniBoundaries/Clean/MuniBoundaries_1990_EdoMex.shp` | Merges post-1990 municipio splits back into their 1990 parent, used by every spatial script |
| `Calculate_Ruggedness.R` | `MuniBoundaries/Clean/Ruggedness_FINAL.xlsx` | Terrain ruggedness index (TRI) |
| `Calculate_PrecipVariability.R` | `Precipitation/PrecipVariability_FINAL.xlsx` | Rainfall coefficient of variation (needs external raster data — see above) |
| `BuildMasterDataset.R` | `Datasets/MasterDataset.xlsx` | Merges every `*_FINAL` table above by municipal code into `DataRaw`/`DataClean` |
| `models_main.R` | `Analysis/Tables/SummaryStatistics_MainModel.xlsx`, `Analysis/Tables/RegressionResults_AllModels.xlsx` | Main model, all robustness checks, and the area-based check; every model's coefficient table, N, dispersion, and pseudo-R² is written to its own tab in `RegressionResults_AllModels.xlsx` |
| `Calculate_CorrelationMatrix.R` | `Analysis/Correlation/CorrelationMatrix_DataRaw.xlsx` + `.png` | Pairwise correlations among `DataRaw` variables |
| `Calculate_DistributionDiagnostics.R` | `Analysis/VarDistribution/DistributionDiagnostics_DataRaw.xlsx` | Skewness/distribution checks per variable |
| `Calculate_EjidoComunidadTerritory_DominioPleno.R` | Console output only | Descriptive statewide statistics quoted in the manuscript |
| `Create_Maps.R` | `Analysis/Maps/map1_*.png` … `map12_*.png` | Municipio-level choropleth maps |

## Variable Tracker

`Datasets/Tracker.xlsx` documents, for every variable, what it measures, why it's in the model, its source, and whether it made it into `MasterDataset.xlsx`. If you add a new variable to `BuildMasterDataset.R`'s `source_vars` list, add a row here too.

## Key Outputs

- `Datasets/MasterDataset.xlsx` — the final municipio-level dataset. `DataRaw` holds every variable pulled in by `BuildMasterDataset.R`'s `source_vars` list and is what every downstream script (`models_main.R`, `Calculate_CorrelationMatrix.R`, `Calculate_DistributionDiagnostics.R`, `Create_Maps.R`) actually reads; `models_main.R` then does its own filtering/transforming on top of it. `DataClean` is a narrower, curated subset of columns written alongside `DataRaw` but not currently read by any script.
- `Analysis/Maps/` — choropleth maps of the response variable and every predictor
- `Analysis/Tables/SummaryStatistics_MainModel.xlsx` — summary statistics for the main-model estimation sample
- `Analysis/Tables/RegressionResults_AllModels.xlsx` — the main model and every robustness check, one tab per model

## References

INEGI. (1990). *XI Censo general de población y vivienda 1990: Tabulados básicos.* Información Demográfica y Social. https://www.inegi.org.mx/programas/ccpv/1990/

INEGI. (1994). *Estado de México. Resultados definitivos. VII censo ejidal.* INEGI. https://books.google.com.pr/books?id=BvaMDwAAQBAJ&source=gbs_navlinks_s

INEGI. (1997). *Estado de México. Datos por ejido y comunidad agraria. XI Censo General de Población y Vivienda, 1990. VII Censo Agropecuario, 1991.* INEGI. https://en.www.inegi.org.mx/app/biblioteca/ficha.html?upc=702825116729

INEGI. (2007). *Censo ejidal (CAE) 2007.* INEGI. https://www.inegi.org.mx/programas/cae/2007/

## Contact / Support

For questions about this repository, contact Athena Tamayo-Luisce.
