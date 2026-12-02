# The source CSV stores Python-style lists of quoted strings. The frozen inputs
# use quotes, escaped quotes and Unicode escapes shared by R string literals.
parse_bgg_list <- function(value) {
  if (is.na(value) || value == "") return(character())
  value <- trimws(value)
  if (!startsWith(value, "[") || !endsWith(value, "]"))
    stop("Expected a bracketed BGG list: ", value)

  inside <- substr(value, 2L, nchar(value) - 1L)
  expr <- str2lang(paste0("c(", inside, ")"))
  # Inspect the syntax tree only. Input is never evaluated.
  if (!is.call(expr) || !identical(expr[[1L]], quote(c)))
    stop("Invalid BGG list: ", value)
  items <- as.list(expr)[-1L]
  if (!is.null(names(items)) || !all(vapply(items, is.character, logical(1))))
    stop("Expected quoted BGG list entries: ", value)
  as.character(unlist(items, use.names = FALSE))
}

bgg_top_tags <- function(lists) {
  counts <- sort(table(unlist(lists, use.names = FALSE)), decreasing = TRUE)
  head(names(counts), 20L)
}

bgg_tag_columns <- function(tags, prefix) {
  # Preserve released column names such as cat_Childrens.Game.
  columns <- paste0(prefix, make.names(gsub("'", "", tags, fixed = TRUE)))
  stopifnot(!anyDuplicated(columns))
  columns
}
