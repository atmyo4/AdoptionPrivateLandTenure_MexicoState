library(sf)
library(readxl)
library(dplyr)

################################################################################
# State-level descriptive figures for Estado de Mexico, in two parts:
#
#   PART 1 - BASELINE (1991 Censo Ejidal, pre-reform snapshot)
#     - number of ejidos / agrarian comunidades
#     - % of the state's territory governed as social-sector (ejido +
#       comunidad) land, combined
#
#   PART 2 - POST-REFORM OUTCOME (2007 Censo Ejidal)
#     - of that social-sector land, how much had converted to full private
#       ownership (dominio pleno) by 2007, vs. how much remained communal
#
################################################################################

base_dir <- "Datasets"

# Total state territory (ha), from the 1990-boundary shapefile used
# throughout the pipeline - shared by both parts below
munis <- st_read(file.path(base_dir, "MuniBoundaries/Clean/MuniBoundaries_1990_EdoMex.shp"), quiet = TRUE)
stopifnot(nrow(munis) == 121)
state_area_ha <- sum(as.numeric(st_area(munis))) / 10000

cat("================================================================\n")
cat("PART 1 - BASELINE (1991 Censo Ejidal)\n")
cat("================================================================\n\n")

# ---- 1a. Number of ejidos / comunidades (statewide) -------------------------
nuclei <- read_excel(file.path(base_dir, "censoejidal1991/ComunidadesShare_Final.xlsx"),
                      sheet = "Ejidos por Municipio")

n_ejidos      <- sum(nuclei$EJIDOS, na.rm = TRUE)
n_comunidades <- sum(nuclei$`COMUNIDADES AGRARIAS`, na.rm = TRUE)

cat("Municipios covered:", nrow(nuclei), "\n")
cat("Number of ejidos:               ", n_ejidos, "\n")
cat("Number of agrarian comunidades: ", n_comunidades, "\n")
cat("Total agrarian nuclei:          ", n_ejidos + n_comunidades, "\n")

# ---- 1b. Combined ejido+comunidad land area (ha), 1991 ----------------------
land_1991 <- read_excel(file.path(base_dir, "censoejidal1991_RD/Clean/CensoEjidal1991-RD-FINAL.xlsx"),
                         sheet = "Supp")

social_sector_ha_1991 <- sum(land_1991$superficie_total_ha, na.rm = TRUE)
cat("\nMunicipios with land-area data:", sum(!is.na(land_1991$superficie_total_ha)), "of", nrow(land_1991), "\n")
cat("Combined ejido+comunidad land area, 1991 (ha):", format(social_sector_ha_1991, big.mark = ","), "\n")

pct_social_sector_1991 <- social_sector_ha_1991 / state_area_ha * 100
cat("\n% of state territory under ejido+comunidad tenure, 1991 (combined):",
    round(pct_social_sector_1991, 1), "%\n")

cat("\n(No source in this project splits hectares by ejido vs. comunidad,",
    "only the nuclei counts above are split by type.)\n")

cat("\n================================================================\n")
cat("PART 2 - POST-REFORM OUTCOME (2007 Censo Ejidal)\n")
cat("================================================================\n\n")

# ---- 2a. Ejido+comunidad land area (2007) and the dominio pleno portion ----
# a_tot - total ejido+comunidad land area per municipio (ha), 2007
# a_dp  - area within that land that had opted into dominio pleno (ha)
# 2 of 121 municipios have no row at all in this source (Xalatlaco - small,
# likely a genuine data gap; Nezahualcoyotl - fully urbanized, plausibly has
# no ejido/comunidad land to report). 3 further municipios have a_tot but no
# a_dp (absent from the census's dominio-pleno table, Cuadro 37) - excluded
# from the a_dp sum, not treated as zero.
d2007 <- read_excel(file.path(base_dir, "censoejidal2007/EdoMX_CensoEjidal2007_FINAL.xlsx"))

cat("Municipios in source:", nrow(d2007), "of 121 (2 missing - see script header)\n")
cat("Municipios with a_tot but no a_dp (excluded from the a_dp sum):",
    sum(is.na(d2007$a_dp)), "\n\n")

a_tot_all   <- sum(d2007$a_tot, na.rm = TRUE)                       # every municipio with land-area data
a_tot_dpsub <- sum(d2007$a_tot[!is.na(d2007$a_dp)], na.rm = TRUE)   # restricted to municipios where a_dp is known
a_dp_total  <- sum(d2007$a_dp, na.rm = TRUE)
a_remaining <- a_tot_dpsub - a_dp_total                             # still ejido/comunidad (did not adopt), among the a_dp-known municipios

cat("Total ejido+comunidad land area, 2007 (ha):          ", format(a_tot_all, big.mark = ","), "\n")
cat("  - of which, in municipios with known a_dp (ha):    ", format(a_tot_dpsub, big.mark = ","), "\n")
cat("Area converted to dominio pleno (ha):                ", format(a_dp_total, big.mark = ","), "\n")
cat("Area remaining under ejido/comunidad tenure (ha):     ", format(a_remaining, big.mark = ","), "\n")

dp_area_share <- a_dp_total / a_tot_dpsub * 100
cat("\nShare of (known) ejido+comunidad land converted to dominio pleno:",
    round(dp_area_share, 1), "%\n")
cat("Share remaining under ejido/comunidad tenure:                     ",
    round(100 - dp_area_share, 1), "%\n")

# ---- 2b. Express both as a share of the state's total territory ------------
cat("\nTotal state territory (ha):", format(state_area_ha, big.mark = ","), "\n")

cat("\n% of STATE TERRITORY converted to dominio pleno:        ",
    round(a_dp_total / state_area_ha * 100, 1), "%\n")
cat("% of STATE TERRITORY still ejido/comunidad (not adopted):",
    round(a_remaining / state_area_ha * 100, 1), "%\n")
cat("% of STATE TERRITORY that is ejido/comunidad land, 2007 (adopted + not):",
    round(a_tot_dpsub / state_area_ha * 100, 1), "%\n")

cat("\n(No hectare-level 'certified/measured' figure exists in the source -",
    "only nuclei counts are measured, captured by share_meas in MasterDataset.)\n")

# ---- 2c. Share of NUCLEI (not area) that adopted dominio pleno -------------
# n_meas - nuclei measured under PROCEDE; n_dp - nuclei that adopted dominio
# pleno; n_nuc - all agrarian nuclei (measured or not). This is the nuclei-
# count counterpart to the area-based dp_area_share above, and is the basis
# for dp_rate (= n_dp/n_meas), the response variable in every model in
# models_main.R.
n_meas_total <- sum(d2007$n_meas, na.rm = TRUE)
n_dp_total   <- sum(d2007$n_dp,   na.rm = TRUE)
n_nuc_total  <- sum(d2007$n_nuc,  na.rm = TRUE)

cat("\nTotal measured nuclei:                 ", n_meas_total, "\n")
cat("Total nuclei that adopted dominio pleno:", n_dp_total, "\n")
cat("Total agrarian nuclei (measured or not):", n_nuc_total, "\n")

cat("\nPooled share of ALL nuclei that were measured under PROCEDE (n_meas/n_nuc):",
    round(n_meas_total / n_nuc_total * 100, 1), "%\n")
cat("Pooled share of MEASURED nuclei that adopted dominio pleno (n_dp/n_meas):",
    round(n_dp_total / n_meas_total * 100, 1), "%\n")
cat("Pooled share of ALL nuclei that adopted dominio pleno (n_dp/n_nuc):      ",
    round(n_dp_total / n_nuc_total * 100, 1), "%\n")

# ---- 2d. Average nucleus size (ha per nucleo), 2007 ------------------------
# ha_per_nucleus = a_tot/n_nuc, by municipio - mean/min/max show how much
# average ejido/comunidad size varies across the state.
#
# ha_per_nucleus_meas is an APPROXIMATION, not a true measured-only figure:
# no hectare-level breakdown by measured status exists in the source (only
# nuclei counts are measured - see the note after 2a above), so this takes
# the weighted mean of each municipio's ha_per_nucleus, weighted by that
# municipio's n_meas. It assumes measured and unmeasured nuclei are
# similarly sized within a municipio, which cannot be verified from this
# aggregated, municipio-level data.
d2007 <- d2007 |> mutate(ha_per_nucleus = a_tot / n_nuc)
ha_dat <- d2007 |> filter(!is.na(ha_per_nucleus), !is.na(n_meas))

cat("\nAverage nucleus size (ha per nucleo), by municipio, 2007:\n")
cat("  Mean:", round(mean(ha_dat$ha_per_nucleus), 1), "ha\n")
cat("  Min: ", round(min(ha_dat$ha_per_nucleus), 1),
    "ha (", ha_dat$muni[which.min(ha_dat$ha_per_nucleus)], ")\n")
cat("  Max: ", round(max(ha_dat$ha_per_nucleus), 1),
    "ha (", ha_dat$muni[which.max(ha_dat$ha_per_nucleus)], ")\n")

ha_per_nucleus_meas <- weighted.mean(ha_dat$ha_per_nucleus, w = ha_dat$n_meas, na.rm = TRUE)
cat("\nMean nucleus size among MEASURED nuclei (approx., see note above):",
    round(ha_per_nucleus_meas, 1), "ha\n")

cat("\nFor comparison, average hectares converted per ADOPTING nucleus (a_dp/n_dp):",
    round(a_dp_total / n_dp_total, 1), "ha\n")

# ---- 2e. Medians (less sensitive to a few large municipios than the means
# and pooled/weighted figures above) ------------------------------------
wtd_median <- function(x, w) {
  ord <- order(x)
  x <- x[ord]; w <- w[ord]
  x[which(cumsum(w) / sum(w) >= 0.5)[1]]
}

cat("\nMedian nucleus size (ha per nucleo), unweighted, across municipios:",
    round(median(ha_dat$ha_per_nucleus), 1), "ha\n")
cat("Median nucleus size among MEASURED nuclei (weighted by n_meas, approx.):",
    round(wtd_median(ha_dat$ha_per_nucleus, ha_dat$n_meas), 1), "ha\n")

# dp_area_share (a_dp/a_tot) is already in d2007 as a 0-1 proportion, per
# municipio. The median here is far below the pooled/weighted 5.2% above
# (dp_area_share <- a_dp_total / a_tot_dpsub * 100) because that pooled
# figure is dominated by a handful of municipios with large converted
# hectarage, while most municipios individually converted very little.
dp_share_dat <- d2007 |> filter(!is.na(dp_area_share))
cat("\nMedian dp_area_share (a_dp/a_tot) across", nrow(dp_share_dat), "municipios:",
    round(median(dp_share_dat$dp_area_share) * 100, 1), "%\n")

