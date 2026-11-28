# Fit comparison for the "Factor Structures" visualization
# (https://bnpersson.github.io/visualizations/factor-structures/, Section 4).
#
# Nine Neuroticism items, three facets (Anxiety, Depression, Vulnerability) of
# three items each. Data are simulated from four population models, and a
# correlated-factors (CF) model and a bifactor (BF) model are fitted to every
# sample. With three facets the higher-order model is just-identified at the
# second order and fits exactly like the CF model, so it is not fitted
# separately (checked once below).
#
# Population models:
#   exact     CF model, exactly as specified
#   small     CF model plus three cross-loadings of .15 (A3 on Dep, D3 on Vul, V3 on Anx)
#   moderate  the same three cross-loadings at .30
#   bifactor  a bifactor model whose specific loadings are not proportional to
#             the general ones, i.e. not reachable by the CF/higher-order model
#
# Output: summary JSON embedded in the page.

suppressPackageStartupMessages({
  library(lavaan)
  library(MASS)
  library(parallel)
  library(jsonlite)
})

items  <- c("A1", "A2", "A3", "D1", "D2", "D3", "V1", "V2", "V3")
facet  <- rep(1:3, each = 3)

# ---- Population correlation matrices ----------------------------------------
std_cov <- function(L, Phi) {
  common <- L %*% Phi %*% t(L)
  Sigma  <- common + diag(1 - diag(common))
  stopifnot(all(diag(common) < 1), min(eigen(Sigma)$values) > 0)
  dimnames(Sigma) <- list(items, items)
  Sigma
}

lambda <- c(.80, .75, .70, .75, .70, .65, .70, .65, .60)
gamma  <- c(.80, .70, .75)                       # facet loadings on N
Phi_cf <- outer(gamma, gamma); diag(Phi_cf) <- 1 # implied facet correlations

cf_population <- function(cross) {
  L <- matrix(0, 9, 3)
  L[cbind(1:9, facet)] <- lambda
  L[3, 2] <- cross   # A3 on Depression
  L[6, 3] <- cross   # D3 on Vulnerability
  L[9, 1] <- cross   # V3 on Anxiety
  std_cov(L, Phi_cf)
}

bf_population <- function() {
  # General and specific loadings move in opposite directions within each facet,
  # so their ratio is far from constant (the higher-order model needs it constant)
  L <- matrix(0, 9, 4)
  L[, 1] <- c(.50, .60, .70, .50, .60, .70, .50, .60, .70)
  L[cbind(1:9, facet + 1)] <- c(.60, .45, .30, .60, .45, .30, .60, .45, .30)
  std_cov(L, diag(4))
}

populations <- list(
  exact    = cf_population(0),
  small    = cf_population(.15),
  moderate = cf_population(.30),
  bifactor = bf_population()
)

# ---- Models -----------------------------------------------------------------
m_cf <- "
  Anx =~ A1 + A2 + A3
  Dep =~ D1 + D2 + D3
  Vul =~ V1 + V2 + V3
"
m_ho <- paste(m_cf, "N =~ Anx + Dep + Vul")
m_bf <- "
  N   =~ A1 + A2 + A3 + D1 + D2 + D3 + V1 + V2 + V3
  Anx =~ A1 + A2 + A3
  Dep =~ D1 + D2 + D3
  Vul =~ V1 + V2 + V3
"

fit_one <- function(model, dat, orthogonal = FALSE) {
  fit <- tryCatch(
    suppressWarnings(cfa(model, data = dat, std.lv = TRUE, orthogonal = orthogonal)),
    error = function(e) NULL)
  if (is.null(fit) || !lavInspect(fit, "converged")) return(NULL)
  fit
}

one_rep <- function(Sigma, n) {
  dat <- as.data.frame(mvrnorm(n, rep(0, 9), Sigma))
  names(dat) <- items
  cf <- fit_one(m_cf, dat)
  bf <- fit_one(m_bf, dat, orthogonal = TRUE)
  if (is.null(cf) || is.null(bf)) return(NULL)
  fm <- c("chisq", "df", "cfi", "rmsea", "srmr", "aic", "bic")
  a <- fitMeasures(cf, fm); b <- fitMeasures(bf, fm)
  lrt_p <- pchisq(a["chisq"] - b["chisq"], a["df"] - b["df"], lower.tail = FALSE)
  c(cf = a, bf = b, lrt_p = unname(lrt_p),
    bf_proper = as.numeric(suppressWarnings(lavInspect(bf, "post.check"))),
    cf_proper = as.numeric(suppressWarnings(lavInspect(cf, "post.check"))))
}

# ---- Sanity check: higher-order == correlated factors with three facets -----
set.seed(1)
chk <- as.data.frame(mvrnorm(500, rep(0, 9), populations$small)); names(chk) <- items
chi_cf <- fitMeasures(cfa(m_cf, chk, std.lv = TRUE), "chisq")
chi_ho <- fitMeasures(cfa(m_ho, chk, std.lv = TRUE), "chisq")
cat(sprintf("Check: chisq CF = %.4f, HO = %.4f\n", chi_cf, chi_ho))

# ---- Simulation -------------------------------------------------------------
Ns   <- c(200, 500, 1000)
reps <- 1000
grid <- expand.grid(truth = names(populations), n = Ns, stringsAsFactors = FALSE)

cl <- makeCluster(max(1, detectCores() - 2))
clusterEvalQ(cl, suppressPackageStartupMessages({ library(lavaan); library(MASS) }))
clusterExport(cl, c("items", "m_cf", "m_bf", "fit_one", "one_rep", "populations"))
clusterSetRNGStream(cl, 20261015)

results <- lapply(seq_len(nrow(grid)), function(g) {
  truth <- grid$truth[g]; n <- grid$n[g]
  t0 <- Sys.time()
  out <- parLapply(cl, seq_len(reps), function(r, truth, n) one_rep(populations[[truth]], n),
                   truth = truth, n = n)
  ok  <- Filter(Negate(is.null), out)
  res <- do.call(rbind, ok)
  cat(sprintf("%-9s N=%4d: %d/%d converged (%.0fs)\n", truth, n, nrow(res), reps,
              as.numeric(difftime(Sys.time(), t0, units = "secs"))))
  list(truth = truth, n = n, res = res)
})
stopCluster(cl)

# ---- Summaries --------------------------------------------------------------
hist_counts <- function(x, breaks) {
  x <- pmin(pmax(x, min(breaks)), max(breaks) - 1e-12)
  as.integer(table(cut(x, breaks, right = FALSE, include.lowest = TRUE)))
}
cfi_breaks <- seq(-0.01, 0.05, by = 0.0025)
bic_breaks <- seq(-60, 60, by = 5)

summ <- lapply(results, function(x) {
  r <- x$res
  d_cfi <- r[, "bf.cfi"] - r[, "cf.cfi"]
  d_bic <- r[, "bf.bic"] - r[, "cf.bic"]
  list(
    truth = x$truth, n = x$n, reps = nrow(r),
    bf_higher_cfi   = mean(d_cfi > 0),
    bf_cfi_by_01    = mean(d_cfi >= 0.01),
    bf_lower_rmsea  = mean(r[, "bf.rmsea"] < r[, "cf.rmsea"]),
    bf_lower_aic    = mean(r[, "bf.aic"] < r[, "cf.aic"]),
    bf_lower_bic    = mean(d_bic < 0),
    lrt_sig         = mean(r[, "lrt_p"] < .05),
    bf_improper     = mean(r[, "bf_proper"] == 0),
    cf_cfi_mean     = mean(r[, "cf.cfi"]),   bf_cfi_mean   = mean(r[, "bf.cfi"]),
    cf_rmsea_mean   = mean(r[, "cf.rmsea"]), bf_rmsea_mean = mean(r[, "bf.rmsea"]),
    cf_cfi_ge95     = mean(r[, "cf.cfi"] >= .95),
    cf_rmsea_le06   = mean(r[, "cf.rmsea"] <= .06),
    d_cfi_hist = hist_counts(d_cfi, cfi_breaks),
    d_bic_hist = hist_counts(d_bic, bic_breaks)
  )
})

out <- list(
  generated = format(Sys.Date()), lavaan = as.character(packageVersion("lavaan")),
  reps = reps, cfi_breaks = cfi_breaks, bic_breaks = bic_breaks,
  populations = lapply(populations, function(S) round(unname(S), 4)),
  cells = summ
)
args <- commandArgs(trailingOnly = TRUE)
out_file <- if (length(args)) args[1] else "fit_comparison.json"
write_json(out, out_file, auto_unbox = TRUE, digits = 5)
cat("Wrote", out_file, "\n")
