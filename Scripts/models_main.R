library(tidyverse)
library(readxl)
library(car)       # vif()
library(ggplot2)
library(writexl)

# ---- 1. Read the final file (edit the path) --------------------------------
d <- read_excel("Datasets/MasterDataset.xlsx", sheet = "DataRaw")

# MasterDataset carries nuclei counts (n_nuc/n_meas/n_dp) but not the
# hectare-level columns (a_tot/a_dp/dp_area_share) needed for the area-based
# robustness check below, so those are pulled in directly from the 2007
# census source and joined on mun_code (coerced to match type; verified
# against MasterDataset's own n_nuc/n_meas/n_dp, which match exactly for
# every joined row).
area_2007 <- read_excel("Datasets/censoejidal2007/EdoMX_CensoEjidal2007_FINAL.xlsx") |>
  transmute(mun_code = as.character(as.integer(suppressWarnings(as.numeric(mun_code)))),
            a_tot, a_dp, dp_area_share)
d <- d |>
  mutate(mun_code = as.character(as.integer(mun_code))) |>
  left_join(area_2007, by = "mun_code")


# ---- 2. Transformations ------------------------------------------------------
# log the skewed variables; shares (Comunidad_share, *_share) are already on
# a 0-100 scale and left untransformed
d <- d |>
  mutate(log_ejid        = log(ejidatarios_pnucleus),
         log_ejido_size  = log(ejido_size_ha))

# ---- 3. Variable sets (EDIT HERE) --------------------------------------------
# Main model (Section 3.5 / Table 1): one variable per term in the equation
# Parcelization + Migration + Distance + Comunidad + Size + Indigenous +
# Irrigation + Cultivated + Ruggedness + RainCV
vars_main <- c("parcelada_share", "mig_other_state_share", "driving_dist_km",
               "Comunidad_share", "log_ejido_size", "indigenous_monolingual_share",
               "irrigation_area_share", "cultivated_land_share", "ruggedness_tri",
               "precip_cv_1952_1991")

# Table 3 (Appendix): land-quality/risk block (Size, Irrigation, Cultivated,
# Ruggedness, RainCV) replaced by the cooperation variables
vars_coop <- c("parcelada_share", "mig_other_state_share", "driving_dist_km",
               "Comunidad_share", "indigenous_monolingual_share",
               "groups_per_nucleus", "int_assoc_share", "participation_share",
               "ext_assoc_share")

# All variables used anywhere below, so the analysis sample is complete-case
# across every model (keeps N identical and comparable across tables)
all_vars <- union(union(vars_main, vars_coop),
                   c("irrigation_ejidos_share", "log_ejid", "precip_cv_1992_2007",
                     "indigenous_bilingual_share"))

# ---- 4. Analysis sample ------------------------------------------------------
# dat_raw keeps original units (for the summary-statistics table below);
# dat z-scores every predictor so model coefficients are comparable
dat_raw <- d |>
  filter(!is.na(n_meas), if_all(all_of(all_vars), ~ !is.na(.x)))

dat <- dat_raw |>
  mutate(across(all_of(all_vars), ~ as.numeric(scale(.x))))
cat("N =", nrow(dat), "\n")

build_formula <- function(vars) as.formula(paste("cbind(n_dp, n_meas - n_dp) ~", paste(vars, collapse = " + ")))

f_main <- build_formula(vars_main)

# ---- 4b. Summary statistics (Table 1 style) ----------------------------------
# Computed on dat_raw - the same complete-case sample the main model is
# fit on (N identical across variables, since this project uses listwise
# deletion across all_vars), in each variable's original units, not the
# z-scored/logged versions used inside the regressions
summary_vars <- tribble(
  ~category,                ~variable,                      ~label,
  "Response",               "dp_rate",                      "Dominio pleno adoption rate",
  "Parcelization",          "parcelada_share",               "Parcelada share (%)",
  "External pressure",      "mig_other_state_share",          "Migration, born in another state (%)",
  "External pressure",      "driving_dist_km",                 "Driving distance to Mexico City (km)",
  "Institutional/social",   "Comunidad_share",                 "Comunidad share (%)",
  "Institutional/social",   "indigenous_monolingual_share",    "Indigenous monolingual share (%)",
  "Land & risk",            "ejido_size_ha",                    "Ejido size (ha per nucleo)",
  "Land & risk",            "irrigation_area_share",            "Irrigation share of labored land (%)",
  "Land & risk",            "cultivated_land_share",            "Cultivated land share (%)",
  "Land & risk",            "ruggedness_tri",                   "Terrain ruggedness (TRI)",
  "Land & risk",            "precip_cv_1952_1991",              "Rainfall CV, 1952-1991 (%)"
)

summary_table <- summary_vars |>
  rowwise() |>
  mutate(
    N        = sum(!is.na(dat_raw[[variable]])),
    Mean     = round(mean(dat_raw[[variable]], na.rm = TRUE), 2),
    Std.dev. = round(sd(dat_raw[[variable]], na.rm = TRUE), 2),
    Min      = round(min(dat_raw[[variable]], na.rm = TRUE), 2),
    Max      = round(max(dat_raw[[variable]], na.rm = TRUE), 2)
  ) |>
  ungroup() |>
  select(Category = category, Variable = label, N, Mean, Std.dev., Min, Max)

cat("\n================================================================\n")
cat("TABLE 1 - SUMMARY STATISTICS (main-model estimation sample)\n")
cat("================================================================\n")
print(summary_table, n = Inf)

tables_dir <- "Analysis/Tables"
dir.create(tables_dir, showWarnings = FALSE, recursive = TRUE)
write_xlsx(list(SummaryStatistics = summary_table),
           path = file.path(tables_dir, "SummaryStatistics_MainModel.xlsx"))

# ---- 5. Collinearity check before reading any coefficient --------------------
print(round(cor(dat[vars_main]), 2))
m0 <- glm(f_main, family = binomial, data = dat)
print(vif(m0))                       # worry above about 5

# ---- 6. Reporting helper -----------------------------------------------------
# For every model, print: coefficients, the naive binomial SE, the
# dispersion-corrected ("robust") quasibinomial SE from its own quasibinomial
# refit, the estimated dispersion, and McFadden's pseudo-R^2
# (1 - residual deviance / null deviance), under a heading that names which
# section/table of the paper the result belongs to.
report_model <- function(formula, label, data = dat) {
  binom_fit <- glm(formula, family = binomial,      data = data)
  quasi_fit <- glm(formula, family = quasibinomial, data = data)

  cat("\n================================================================\n")
  cat(label, "\n")
  cat("================================================================\n")
  cat("N =", nrow(data), "\n\n")

  s_binom <- summary(binom_fit)$coefficients
  s_quasi <- summary(quasi_fit)$coefficients

  tbl <- data.frame(
    term            = rownames(s_binom),
    estimate        = round(s_binom[, "Estimate"], 3),
    odds_ratio      = round(exp(s_binom[, "Estimate"]), 3),
    se_binomial     = round(s_binom[, "Std. Error"], 3),
    se_robust_quasi = round(s_quasi[, "Std. Error"], 3),
    p_value_robust  = round(s_quasi[, "Pr(>|t|)"], 3)
  )
  print(tbl, row.names = FALSE)

  disp      <- summary(quasi_fit)$dispersion
  pseudo_r2 <- 1 - binom_fit$deviance / binom_fit$null.deviance

  cat("\nDispersion (quasibinomial):", round(disp, 2), "\n")
  cat("McFadden pseudo-R^2:       ", round(pseudo_r2, 3), "\n")

  # Same coefficient table, with the model's N/dispersion/pseudo-R^2
  # appended as extra rows, for the per-model tab written to
  # RegressionResults_AllModels.xlsx at the end of this script.
  tbl_for_export <- bind_rows(
    tbl,
    data.frame(term = "", estimate = NA, odds_ratio = NA,
               se_binomial = NA, se_robust_quasi = NA, p_value_robust = NA),
    data.frame(term = c("N", "Dispersion (quasibinomial)", "McFadden pseudo-R2"),
               estimate = c(nrow(data), round(disp, 2), round(pseudo_r2, 3)),
               odds_ratio = NA, se_binomial = NA, se_robust_quasi = NA, p_value_robust = NA)
  )

  invisible(tbl_for_export)
}

# ---- 7. Main model (Section 3.5, Table 1) ------------------------------------
res_main <- report_model(f_main, "MAIN MODEL (Section 3.5, Table 1) - dp/meas, full sample")

# ---- 8. Robustness 1 of 4 (Section 3.6, Appendix Table 2) -------------------
# Alternative measures, swapped in one at a time against the main model


res_rob1_raincv <- report_model(
  build_formula(replace(vars_main, vars_main == "precip_cv_1952_1991", "precip_cv_1992_2007")),
  "ROBUSTNESS 1 of 4 (Appendix Table 2, col 2) - adoption-period rainfall CV (1992-2007) in place of pre-reform CV"
)


res_rob1_irrig <- report_model(
  build_formula(replace(vars_main, vars_main == "irrigation_area_share", "irrigation_ejidos_share")),
  "ROBUSTNESS 1 of 4 (Appendix Table 2, col 4) - share of ejidos with irrigation in place of irrigated-area share"
)

res_rob1_logejid <- report_model(
  build_formula(replace(vars_main, vars_main == "log_ejido_size", "log_ejid")),
  "ROBUSTNESS 1 of 4 (Appendix Table 2, col 5) - ejidatarios per nucleo in place of hectares per nucleo"
)

res_rob1_bilingual <- report_model(
  build_formula(replace(vars_main, vars_main == "indigenous_monolingual_share", "indigenous_bilingual_share")),
  "ROBUSTNESS 1 of 4 (Appendix Table 2, col 6) - bilingual indigenous-language share in place of monolingual share"
)

# ---- 9. Robustness 2 of 4 (Section 3.6, Appendix Table 3) -------------------
# Land-quality/risk block replaced wholesale by cooperation variables

res_rob2_coop <- report_model(
  build_formula(vars_coop),
  "ROBUSTNESS 2 of 4 (Appendix Table 3) - cooperation variables in place of land-quality/risk block"
)

# ---- 10. Robustness 3 of 4 (Section 3.6, Appendix Table 4) ------------------
# Restrict to municipalities with at least three measured nuclei, to check
# sensitivity to small denominators

res_rob3_nmeas3 <- report_model(f_main, "ROBUSTNESS 3 of 4 (Appendix Table 4) - n_meas >= 3 subsample",
                                 data = filter(dat, n_meas >= 3))

# ---- 11. Robustness 4 of 4 (Section 3.6, Appendix Table 5) ------------------
# Use all nuclei, not just measured ones, as the denominator - tests the
# combined probability of entering PROCEDE and adopting

f_nuc <- as.formula(paste("cbind(n_dp, n_nuc - n_dp) ~", paste(vars_main, collapse = " + ")))

res_rob4_allnuc <- report_model(f_nuc, "ROBUSTNESS 4 of 4 (Appendix Table 5) - all nuclei as denominator",
                                 data = filter(dat, !is.na(n_nuc)))

# ---- 12. Area-based robustness check (fractional response) -----------------
# Same predictors as the main model (vars_main), but the response is
# dp_area_share = a_dp/a_tot (hectares converted to dominio pleno / total
# ejido+comunidad hectares) instead of dp_rate = n_dp/n_meas (nuclei
# converted / nuclei measured). Tests whether the main model's predictors
# explain the INTENSITY of land conversion, not just whether a nucleus
# adopted at all - the two can diverge, since most adopting nuclei convert
# only part of their land (see Calculate_EjidoComunidadTerritory_DominioPleno.R).
#
# Fit as a fractional response model - quasibinomial logit on a continuous
# [0,1] outcome, with no trial counts/weights (the standard
# Papke-Wooldridge approach) - not a binomial count model, since
# dp_area_share is a share of hectares, not a literal trial count. report_model()
# still fits a binomial version too, for comparability with the other
# tables; expect (and ignore) its "non-integer #successes" warning.
dat_area_raw <- dat_raw |> filter(!is.na(dp_area_share))
dat_area <- dat_area_raw |>
  mutate(across(all_of(vars_main), ~ as.numeric(scale(.x))))
cat("\nN (area-based robustness) =", nrow(dat_area), "\n")

f_area <- as.formula(paste("dp_area_share ~", paste(vars_main, collapse = " + ")))
res_area <- report_model(f_area, "ROBUSTNESS (Area-based) - dp_area_share (a_dp/a_tot) in place of dp_rate (n_dp/n_meas)",
                          data = dat_area)

# ---- 13. Export every model's results to one workbook, one tab per model ----
# Sheet names are <=31 chars (Excel's limit) and map 1:1 to the models above.
regression_results <- list(
  Main_Table1               = res_main,
  AppTable2_RainCV9207       = res_rob1_raincv,
  AppTable2_IrrigEjidos      = res_rob1_irrig,
  AppTable2_LogEjidatarios   = res_rob1_logejid,
  AppTable2_IndigBilingual   = res_rob1_bilingual,
  AppTable3_Cooperation      = res_rob2_coop,
  AppTable4_NmeasGE3         = res_rob3_nmeas3,
  AppTable5_AllNuclei        = res_rob4_allnuc,
  AreaBased_DPAreaShare      = res_area
)
write_xlsx(regression_results,
           path = file.path(tables_dir, "RegressionResults_AllModels.xlsx"))
cat("\nSaved:", file.path(tables_dir, "RegressionResults_AllModels.xlsx"), "\n")
