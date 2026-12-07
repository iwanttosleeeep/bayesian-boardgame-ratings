# Read selected model declarations without running an original fitting script.
model_declarations <- function(path, names, values=list()) {
  declarations <- Filter(function(expr)
    is.call(expr) && identical(expr[[1L]],quote(`<-`)) &&
      is.symbol(expr[[2L]]) && as.character(expr[[2L]]) %in% names,
    as.list(parse(path)))
  stopifnot(length(declarations)==length(names))
  env <- list2env(values)
  for (expr in declarations) eval(expr,env)
  mget(names,env,inherits=FALSE)
}
