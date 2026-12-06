# Draws the raster copies of the hex logo and the site icons from their two SVG
# masters, offline: man/figures/logo.svg, the logo, and
# pkgdown/favicon/favicon.svg, the same hexagon and motif without the wordmark,
# which cannot be read at 16 or 32 pixels.
#
# It writes three sets of files. man/figures/logo.png is the copy that the
# README, the package's help page and the R site's Open Graph card show, at
# the 240 x 278 pixels that usethis::use_logo() gives a logo. pkgdown/favicon/ receives the icons that pkgdown links from
# every page when the folder holds them (favicon.ico, favicon-96x96.png,
# apple-touch-icon.png and site.webmanifest, with the two icons that the
# manifest names), and pkgdown copies the folder into the site as it stands.
# python/docs/assets/ receives the Python site's copy of the logo and its
# 48-pixel icon. pkgdown::build_favicons() makes a similar set by sending the
# logo to realfavicongenerator.net, but it would draw the icons with the
# wordmark.
#
# Run from anywhere:  Rscript r/pkgdown/build_favicons.R
# It needs the rsvg and magick packages, and it replaces the files it writes.

args <- commandArgs(trailingOnly = FALSE)
here <- dirname(normalizePath(sub("^--file=", "", args[grep("^--file=", args)]),
                              winslash = "/"))
pkg <- dirname(here)
root <- dirname(pkg)
logo <- file.path(pkg, "man", "figures", "logo.svg")
icons <- file.path(here, "favicon")
master <- file.path(icons, "favicon.svg")
assets <- file.path(root, "python", "docs", "assets")

for (name in c("rsvg", "magick", "jsonlite"))
  if (!requireNamespace(name, quietly = TRUE)) stop("This script needs the ", name, " package.")
stopifnot(file.exists(logo), file.exists(master), dir.exists(dirname(assets)))

rsvg::rsvg_png(logo, file.path(pkg, "man", "figures", "logo.png"), width = 240, height = 278)

# Every file in the folder other than its master is drawn below, so the rest
# are removed first, which keeps a file of an older set from lingering on the
# site. The master is matched by name, never by path.
old <- list.files(icons, full.names = TRUE)
unlink(old[basename(old) != "favicon.svg"])

# The master is square, so each icon is the whole drawing, scaled, on a
# transparent ground.
png_icon <- function(size, file) rsvg::rsvg_png(master, file, width = size, height = size)
png_icon(96, file.path(icons, "favicon-96x96.png"))
png_icon(180, file.path(icons, "apple-touch-icon.png"))
png_icon(192, file.path(icons, "web-app-manifest-192x192.png"))
png_icon(512, file.path(icons, "web-app-manifest-512x512.png"))

# One .ico file holds the three sizes that a browser chooses from.
ico <- magick::image_join(lapply(c(16, 32, 48), function(size)
  magick::image_read(rsvg::rsvg_png(master, width = size, height = size))))
magick::image_write(ico, file.path(icons, "favicon.ico"), format = "ico")

# The paths of the icons are relative, so that they resolve beside the manifest
# under /mixedcheck/r/.
manifest <- list(
  name = "mixedcheck",
  short_name = "mixedcheck",
  icons = list(
    list(src = "web-app-manifest-192x192.png", sizes = "192x192", type = "image/png"),
    list(src = "web-app-manifest-512x512.png", sizes = "512x512", type = "image/png")),
  theme_color = "#ffffff",
  background_color = "#ffffff",
  display = "standalone")
writeLines(jsonlite::toJSON(manifest, auto_unbox = TRUE, pretty = TRUE),
           file.path(icons, "site.webmanifest"), useBytes = TRUE)

dir.create(assets, showWarnings = FALSE)
stopifnot(file.copy(logo, file.path(assets, "logo.svg"), overwrite = TRUE))
png_icon(48, file.path(assets, "favicon.png"))

cat("Wrote man/figures/logo.png,", paste(sort(list.files(icons)), collapse = ", "),
    "and python/docs/assets/logo.svg and favicon.png.\n")
