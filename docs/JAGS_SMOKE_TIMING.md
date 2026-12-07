# JAGS smoke timing and run status

Timed with R 4.5.3, JAGS 4.3.2 and rjags 4.18 on the local Mac. Each check ran two chains on the full corrected cohort. The iteration columns are adaptation + burn-in + sampling per chain.

| Model | Games | Smoke iterations | Time per 1,000 | Original full iterations | Projected full run |
| --- | ---: | --- | ---: | --- | ---: |
| [M1b Baseline](../outputs/JAGS_smoke/M1b_Baseline.csv) | 6,416 | 50 + 25 + 100 | 147.1 s | 2,000 + 2,000 + 4,000–12,000 | 19.6–39.2 min |
| [M1b ExternalSD](../outputs/JAGS_smoke/M1b_ExternalSD.csv) | 6,416 | 50 + 25 + 100 | 147.7 s | 2,000 + 2,000 + 4,000–12,000 | 19.7–39.4 min |
| [M2 NB](../outputs/JAGS_smoke/M2_NB.csv) | 19,440 | 1 + 1 + 3 | ~6.10 h | 1,000 + 1,000 + 4,000 | ~36.6 h |
| [M2 Poisson](../outputs/JAGS_smoke/M2_Poisson.csv) | 19,440 | 1 + 1 + 3 | ~5.35 h | 1,000 + 1,000 + 4,000 | ~32.1 h |

M1b timings use the measured sampling segment and extrapolate that rate across the full iteration schedule. M2 smoke tests used shorter trials after longer smoke attempts were stopped. M2 timings amortize compilation and setup over five iterations, so the projections are rough orders of magnitude for planning. The original formal runners use four parallel workers. Projections assume ideal chain-level parallelism and exclude postprocessing, diagnostic retries and hardware contention.

Both M2 JAGS checks produced finite draws with the expected dimensions. The short M2 runs reported incomplete adaptation, as expected for one adaptation iteration. None of the smoke trials supplies convergence evidence for a formal fit.

The complete JAGS pipeline exceeds this environment's time budget. Formal PR B fits and the downstream tables and figures remain pending. The existing corrected MH results continue to supply the cross-check. [Full commands](RERUN_JAGS.md)
