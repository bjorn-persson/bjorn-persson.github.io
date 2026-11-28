# Build: "Three ways two groups can differ" — an interactive covariance-comparison explainer

## Context

I maintain a website of interactive visualizations explaining statistical concepts. I want a new one that shows how two multivariate distributions can differ in **location**, **shape**, and **dispersion**, and which summary statistics respond to which kind of difference. The motivating literature is multivariate sex differences (Mahalanobis *D*, Del Giudice's masculinity–femininity indices), but the viz should read as a general statistics explainer — the groups are just "Group A" and "Group B" unless I say otherwise.

**First step: inspect the existing site** and match its stack, layout, colour conventions, typography, and how other visualizations are structured (controls placement, readout styling, explanatory text). Do not produce a standalone page in a different framework. If the stack isn't obvious from the repo, ask me before writing code.

## The concept in one paragraph

A bivariate normal distribution is an ellipse. Two groups are two ellipses. They can differ in where they sit (**location** — centroids), how big they are (**dispersion** — the area of the ellipse), and how they're shaped and oriented (**shape** — the correlation structure). Different statistics are sensitive to different layers: Mahalanobis *D* sees only location; the generalized-variance ratio sees only dispersion; the Frobenius distance between correlation matrices sees shape but conflates rotation with elongation. The point of the viz is to make that selectivity visible: change one thing, watch which numbers move and which stay pinned.

## Mathematics (p = 2 throughout)

Group A: mean vector μ_A, covariance Σ_A. Group B: μ_B, Σ_B. Each Σ is parameterized by σ₁, σ₂, r (so Σ = [[σ₁², rσ₁σ₂],[rσ₁σ₂, σ₂²]]). Keep |r| < 1 to preserve positive-definiteness.

**Pooled quantities** (equal-weight population pooling):
- Σ_pooled = (Σ_A + Σ_B) / 2
- R_pooled = cov2cor(Σ_pooled)
- d = (μ_A − μ_B) / sqrt(diag(Σ_pooled)) — the vector of Cohen's *d* values

**Location layer:**
- D_T (Mahalanobis distance) = sqrt(dᵀ R_pooled⁻¹ d)
- ‖d‖ (standardised Euclidean distance) = sqrt(dᵀd) — for contrast
- D_D (sex-directionality effect size) = ‖d‖² / sqrt(dᵀ R_pooled d) — always ≤ D_T
- Centroid axis: direction of d. Discriminant axis: direction of a = R_pooled⁻¹ d. Display the **angle between them** in degrees; it is 0° when r_pooled = 0 and grows with correlation. This angle is the visual encoding of the D_D vs D_T distinction and is the single most important thing on the canvas.

**Shape layer:**
- Normalised Frobenius distance = ‖R_A − R_B‖_F / sqrt(p(p−1)). With p = 2 this reduces exactly to |r_A − r_B|. Compute it generically anyway so the code generalizes.

**Dispersion layer:**
- Generalised-SD ratio: GSD = (|Σ_A| / |Σ_B|)^(1/(2p)). With p = 2 that's the fourth root of the determinant ratio. **Do not** display the raw determinant ratio; it's on a p-fold multiplicative scale and misleads.

**The unifying quantities** — relative eigenvalues:
- λ₁, λ₂ = eigenvalues of Σ_B⁻¹ Σ_A (both real and positive)
- Riemannian distance² = Σ (log λᵢ)²
- This splits exactly into a **volume part** = p · (mean log λ)² and an **anisotropy part** = Σ (log λᵢ − mean log λ)². Volume part is zero iff GSD = 1; anisotropy part is zero iff Σ_A is a scalar multiple of Σ_B.
- Note mean(log λ) = 2 · log(GSD) — display the identity if there's room; it's how the layers connect.

**Optional:** overlap coefficient = 2Φ(−D_T / 2). Only valid under equal covariances; if shown, grey it out or footnote it whenever Σ_A ≠ Σ_B.

## UI specification

### Canvas
- Two ellipses (e.g. 1-SD and 2-SD contours, or a single 95% contour — match whatever the site does elsewhere), one per group, distinct colours, with centroid dots.
- Centroids draggable directly on the canvas.
- Draw the **centroid axis** (through both centroids) and the **discriminant axis** (through the pooled centroid, direction a). Label them. Show the angle between them as an arc with the value.
- Optionally draw the pooled ellipse faintly.
- Axes labelled generically ("Trait X", "Trait Y"). Fixed axis limits so the scene doesn't jump.

### Controls (per group)
- μ₁, μ₂ (also draggable), σ₁, σ₂ (range ~0.3–3), r (range −0.95 to 0.95). Sliders.
- A "link groups" toggle that keeps Group B identical to Group A while off, so users start from equality.

### Presets — the core teaching device
A row of buttons. Each resets to the baseline and then changes **exactly one layer**. Baseline: both groups μ = (0, 0), σ₁ = σ₂ = 1, r = 0.5.

| Preset | Group A change | Expected effect |
|---|---|---|
| **Location** | μ_A = (1, 0) | D_T and D_D move; Frobenius and GSD stay at 0 / 1 |
| **Dispersion** | Σ_A = 1.5 × Σ_B | GSD moves; D and Frobenius stay; anisotropy part = 0 |
| **Rotation** | r_A = −0.5 (σ unchanged) | Frobenius moves; D and GSD stay; anisotropy part > 0, volume part = 0 |
| **Elongation** | Σ_A = [[1.2917, 0.9583],[0.9583, 1.2917]] (same axes as B, |Σ| held equal) | Frobenius moves, GSD stays at exactly 1 |
| **Reset** | back to baseline | all zero / one |

The Rotation and Elongation presets together make the key point: **both move Frobenius, only one changes the eigenvalue spectrum**. Consider a short caption that appears under each preset explaining what just happened and what didn't.

### Readouts
Grouped by layer, updated live. Use a visual cue (e.g. brief highlight) when a value changes, so selectivity is obvious.

- **Location:** D_T, ‖d‖, D_D, axis angle (°)
- **Shape:** normalised Frobenius, r_A, r_B
- **Dispersion:** GSD ratio
- **Both together:** λ₁, λ₂, Riemannian d², split into volume part and anisotropy part

### Panel 2 (below or as a tab): sampling noise
- Same scene, but now draw *n* points per group from the specified distributions (Cholesky). Slider for *n* (e.g. 50–5000, log scale). "Resample" button.
- Readouts show the **sample** versions of the same indices, computed from the drawn data.
- Purpose: set both groups identical, drop *n* to 100, resample repeatedly — the Frobenius readout hovers clearly above zero while D_T stays near zero. Push *n* up and watch the floor sink. Caption: "A distance between two estimated matrices is never zero even when the population matrices are identical. Its expected value shrinks with √n."
- Keep the population-value readouts visible alongside for contrast.

## Reference values for testing

Implement the math, then verify against these. Group B is always the baseline (μ = (0,0), σ = (1,1), r = 0.5). Tolerance 1e-3.

| Preset | D_T | ‖d‖ | D_D | angle° | Frob | GSD | λ₁ | λ₂ | Riem² | vol | aniso |
|---|---|---|---|---|---|---|---|---|---|---|---|
| baseline | 0 | 0 | 0 | — | 0 | 1.0000 | 1.0000 | 1.0000 | 0 | 0 | 0 |
| location | 1.1547 | 1.0000 | 1.0000 | 26.565 | 0 | 1.0000 | 1.0000 | 1.0000 | 0 | 0 | 0 |
| dispersion | 0 | 0 | 0 | — | 0 | 1.2247 | 1.5000 | 1.5000 | 0.3288 | 0.3288 | 0 |
| rotation | 0 | 0 | 0 | — | 1.0000 | 1.0000 | 3.0000 | 0.3333 | 2.4139 | 0 | 2.4139 |
| elongation | 0 | 0 | 0 | — | 0.2419 | 1.0000 | 1.5000 | 0.6667 | 0.3288 | 0 | 0.3288 |
| mixed: μ_A = (0.8, 0.4), Σ_A = [[1.4, 0.2],[0.2, 0.9]] | 0.7524 | 0.8377 | 0.7404 | 13.319 | 0.3218 | 1.1293 | 1.9774 | 0.8226 | 0.5029 | 0.1184 | 0.3845 |

## Pitfalls

- The discriminant axis must use the **pooled** correlation matrix even when the two covariances differ. That is what LDA does, and showing it degrade under unequal covariances is a feature.
- Frobenius conflating rotation and elongation is **the point**, not a bug to fix. Do not "improve" it into a rotation-invariant metric — the Riemannian split is there for that.
- Use the 1/(2p) power for GSD. The raw determinant ratio is wrong for this purpose.
- When both centroids coincide, the axis angle is undefined; hide it rather than showing NaN.
- Correlation sliders must not reach ±1.
- Keep axis limits fixed. Ellipses that rescale the canvas destroy the visual comparison.
- Sampling panel: use a seeded RNG so "resample" is reproducible if the site has that convention.

## Copy

Short explanatory text above the viz, in the same register as the rest of the site. Key sentences to get across, in whatever words fit:
1. Two distributions can differ in where they are, how spread out they are, and how their variables are related — and these are independent.
2. Different statistics see different layers. Mahalanobis *D* sees only location.
3. The angle between the centroid axis and the discriminant axis is the entire difference between "weight each variable by its own effect" and "weight each variable by what it adds given the others."
4. (Panel 2) Distances between estimated matrices have a noise floor that depends on sample size.

Keep it general. Do not mention sex differences in the main copy; a one-line "further reading" pointer to Del Giudice (2024, *Behavior Research Methods*) and to the coastline-paradox framing is fine at the bottom.

## Out of scope

- p > 2. State in a footnote that some phenomena (growth of *D* with number of variables, tail concentration in high dimensions) only appear at higher dimensionality and are not shown.
- Individual-level M-F indices (M-F_D, M-F_T, M-F_P, M-F_C) and discordance regions. That's a separate viz.
- Non-normal distributions.
