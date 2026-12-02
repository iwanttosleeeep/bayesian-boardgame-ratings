## ============================================================================
## 04_variable_dictionary.R
## STAT6106 Project — BoardGameGeek data
## (regenerated 2026-11-21: emits the enriched dictionary matching the
##  delivered variable_dictionary.csv — type / missingness / range / definition;
##  bayes_average correctly labelled as BGG benchmark, NOT model outcome)
##
## Purpose : Generate variable_dictionary.csv documenting every variable in the
##           final feature table: name, type, missing count, missing ratio,
##           value range, definition and business meaning.
## Input   : data/processed/big_features.rds   (from 02_feature_engineering.R)
## Output  : output/variable_dictionary.csv
## Run from the project root directory, e.g.:
##   Rscript 04_variable_dictionary.R
## ============================================================================

source(file.path("code", "P1", "bgg_lists.R"))

proc_dir <- file.path("data", "processed")
out_dir  <- "output"
dir.create(out_dir, showWarnings = FALSE)

big <- readRDS(file.path(proc_dir, "big_features.rds"))

## ---- Definitions -------------------------------------------------------------------
defs <- list(
  id          = c("Unique game identifier", "Primary key, not used in model"),
  primary     = c("Primary game title from the BGG details table", "Game name as recorded in the details source"),
  description = c("Text description of the game", "Text feature, keywords extractable"),
  yearpublished = c("Year first published; values outside 1900-2022 recoded to NA (302 games)",
                    "Reflects era; source of derived game_age (reference year 2022)"),
  minplayers  = c("Minimum number of players supported (0 recoded to NA: 44)", "Entry barrier"),
  maxplayers  = c("Maximum number of players supported (0 recoded to NA: 164)", "Game capacity"),
  playingtime = c("Average playtime in minutes (0 recoded to NA: 774; original NOT capped)",
                  "Time cost, affects player choice"),
  minplaytime = c("Minimum playtime in minutes", "Lower bound of duration"),
  maxplaytime = c("Maximum playtime in minutes", "Upper bound of duration"),
  minage      = c("Minimum recommended player age (0 recoded to NA: 1,301)", "Age barrier"),
  boardgamecategory = c("Game category tags (source list of quoted strings)", "Core category feature"),
  boardgamemechanic = c("Game mechanic tags (source list of quoted strings)", "Core gameplay feature"),
  boardgamefamily   = c("Game series/family tag", "Series affiliation, IP continuity"),
  boardgameexpansion= c("Expansion tag", "Expansion attribute"),
  boardgameimplementation = c("Derived work tag", "Derivation relationship"),
  boardgamedesigner = c("Game designer credits (source list of quoted names)", "Designer brand effect"),
  boardgameartist   = c("Game artist", "Art style, first impression"),
  boardgamepublisher= c("Game publisher", "Publisher reputation"),
  owned     = c("Number of users who own this game", "Market ownership, popularity metric"),
  trading   = c("Number of users trading this game", "Circulation activity"),
  wanting   = c("Number of users on want list", "Latent demand"),
  wishing   = c("Number of users on wish list", "Anticipation, strong demand signal"),
  name      = c("Game name", "Identifier, not used in model"),
  year      = c("Publication year from the ratings table (RAW: not cleaned, retains invalid values; identical to yearpublished where yearpublished is valid — use yearpublished for modelling)",
                "Redundant with yearpublished; kept for reference only"),
  rank      = c("BGG overall site ranking", "Composite quality metric, lower is better"),
  average   = c("Mean user rating on the BGG 1-10 scale. UNMODIFIED: no winsorization/clipping applied",
                "Core target variable, genuine reputation"),
  bayes_average = c("BGG benchmark rating: Bayes-weighted average that shrinks ratings toward the prior mean",
                    "BGG site benchmark for comparison/ranking; NOT used as model outcome"),
  users_rated = c("Number of users who rated it (data pre-filtered to >=30). UNMODIFIED: no winsorization/clipping applied",
                  "Sample size, rating credibility"),
  url       = c("Game detail page link", "Display only"),
  thumbnail = c("Thumbnail link", "Display only"),
  ## derived
  playingtime_capped = c("playingtime capped at 600 min; NA where playtime is unknown (fixed 2026-11-22: NA no longer filled with the cap)",
                         "Outlier-robust playtime for modelling"),
  log_playingtime    = c("log1p of playingtime_capped; NA where playtime is unknown", "Variance-stabilized playtime"),
  maxplayers_capped  = c("maxplayers capped at 36; NA where maxplayers is unknown (fixed 2026-11-22: NA no longer filled with the cap)",
                         "Outlier-robust capacity"),
  zero_raters   = c("1 if users_rated==0 else 0. VERIFIED: constant 0 (data pre-filtered to users_rated>=30)",
                    "Dead column, safe to drop"),
  log_users_rated = c("log1p of users_rated", "Variance-stabilized rating count"),
  game_age      = c("Years since publication (2022 - yearpublished); NA when yearpublished NA", "Game age effect"),
  log_game_age  = c("log1p of game_age; NA when game_age NA", "Log age effect"),
  designer_first= c("First-listed designer of boardgamedesigner", "Designer grouping key"),
  designer_id   = c("Factor keyed by the complete first-listed designer name",
                    "Grouping factor for multilevel model"),
  multi_designer= c("1 when the source lists multiple designer credits; 0 when it lists one or none", "Collaboration indicator"),
  z_log_users   = c("z-standardized log_users_rated: (x-mean)/sd on full data", "Standardized predictor"),
  z_game_age    = c("z-standardized log_game_age (NOTE: standardizes the LOG of game age, matching delivered data)",
                    "Standardized predictor"),
  z_log_play    = c("z-standardized log_playingtime: (x-mean)/sd on full data", "Standardized predictor")
)

category_tags <- bgg_top_tags(lapply(big$boardgamecategory, parse_bgg_list))
mechanic_tags <- bgg_top_tags(lapply(big$boardgamemechanic, parse_bgg_list))
tag_labels <- c(setNames(category_tags, bgg_tag_columns(category_tags, "cat_")),
                setNames(mechanic_tags, bgg_tag_columns(mechanic_tags, "mech_")))
stopifnot(setequal(names(tag_labels), grep("^(cat_|mech_)", names(big), value = TRUE)))

## ---- Assemble -----------------------------------------------------------------------
vars  <- names(big)
rows  <- lapply(vars, function(v) {
  x <- big[[v]]
  n_miss <- sum(is.na(x))
  is_ind <- grepl("^(cat_|mech_)", v)
  if (is_ind) {
    prefix <- if (startsWith(v, "cat_")) "cat_" else "mech_"
    kind   <- if (prefix == "cat_") "category" else "mechanic"
    def    <- paste0("Indicator: BGG ", kind, " '", tag_labels[[v]], "'")
    mean_  <- "Indicates presence of this complete BGG tag"
    rng    <- paste0("0/1 (1 for ", sum(x == 1, na.rm = TRUE), " games)")
    dtype  <- "indicator"
  } else {
    d      <- defs[[v]]
    def    <- if (!is.null(d)) d[1] else ""
    mean_  <- if (!is.null(d)) d[2] else ""
    dtype  <- class(x)[1]
    rng    <- if (is.numeric(x)) {
                paste(format(range(x, na.rm = TRUE), digits = 6), collapse = " ~ ")
              } else {
                paste0(length(unique(x[!is.na(x)])), " distinct non-missing values")
              }
  }
  data.frame(Variable_Name = v, Data_Type = dtype, N_Missing = n_miss,
             Missing_Ratio = round(n_miss / nrow(big), 4),
             Value_Range = rng, Definition = def, Business_Meaning = mean_,
             stringsAsFactors = FALSE)
})

desc <- do.call(rbind, rows)
write.csv(desc, file.path(out_dir, "variable_dictionary.csv"),
          row.names = FALSE, fileEncoding = "UTF-8")
cat("Dictionary generated:", nrow(desc), "variables\n")
cat("Saved:", file.path(out_dir, "variable_dictionary.csv"), "\n")
