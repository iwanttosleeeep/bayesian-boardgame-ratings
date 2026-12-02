## ============================================================================
## 02_feature_engineering.R
## STAT6106 Project — BoardGameGeek data
## (regenerated 2026-11-21; parse bug fixed 2026-11-22)
##
## Purpose : Build the features promised in the proposal:
##             - category indicators  : top 20 boardgamecategory -> cat_* (0/1)
##             - mechanic indicators  : top 20 boardgamemechanic -> mech_* (0/1)
##             - designer identifiers : designer_first, designer_id (factor),
##                                      multi_designer (0/1)
##             - standardized continuous variables (mean 0, sd 1):
##                                      z_log_users, z_game_age, z_log_play
## Input   : data/processed/big_clean.rds   (from 01_data_cleaning.R)
## Output  : data/processed/big_features.rds
## Run from the project root directory, e.g.:
##   Rscript 02_feature_engineering.R
##
## ============================================================================

source(file.path("code", "P1", "bgg_lists.R"))

proc_dir <- file.path("data", "processed")
big <- readRDS(file.path(proc_dir, "big_clean.rds"))

# Parse complete list entries before selecting tags or counting designers.
for (field in c("boardgamecategory", "boardgamemechanic")) {
  prefix <- if (field == "boardgamecategory") "cat_" else "mech_"
  lists <- lapply(big[[field]], parse_bgg_list)
  tags <- bgg_top_tags(lists)
  columns <- bgg_tag_columns(tags, prefix)
  for (i in seq_along(tags)) {
    big[[columns[i]]] <- as.integer(vapply(lists, function(items) tags[i] %in% items,
                                           logical(1)))
  }
}

designers <- lapply(big$boardgamedesigner, parse_bgg_list)
big$designer_first <- vapply(designers, function(items) items[1L], character(1))
big$designer_id <- factor(big$designer_first)
big$multi_designer <- as.integer(lengths(designers) > 1L)

## ---- 4. Standardized continuous variables (mean 0, sd 1) ------------------------
## NOTE on naming: z_game_age is the standardized LOG game age
## (scale of log_game_age), matching the delivered data — verified
## corr(z_game_age, log_game_age) = 1.0000 in the delivered CSV.
big$z_log_users <- as.numeric(scale(big$log_users_rated))
big$z_game_age  <- as.numeric(scale(big$log_game_age))
big$z_log_play  <- as.numeric(scale(big$log_playingtime))

## ---- 5. Save ---------------------------------------------------------------------
saveRDS(big, file.path(proc_dir, "big_features.rds"))
cat("02_feature_engineering done\n")
cat("cat_ columns:", length(grep("^cat_", names(big))), "\n")
cat("mech_ columns:", length(grep("^mech_", names(big))), "\n")
cat("multi_designer == 1 count:", sum(big$multi_designer == 1), "\n")
cat("Saved:", file.path(proc_dir, "big_features.rds"), "\n")
