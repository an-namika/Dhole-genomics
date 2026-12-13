library(tidyverse) 

HEST_DIR   <- "~/dhole_project/rohan/hEst"
ROHAN_BASE <- "~/dhole_project/rohan"          # holds size200k_rohmu_2e-4/ and size200k_rohmu_8e-5/
OUT_DIR    <- "~/dhole_project/figures/rohan_by_chromosome"
dir.create(OUT_DIR, showWarnings = FALSE, recursive = TRUE)
FONT <- "serif"

ROHMUS   <- c("2e-4", "8e-5")
Y_MAX_KB <- 3      # top of the y-axis, heterozygosity per kb; raise it if points are cut off

SHOW <- c("India (wild)", "San Diego Zoo", "Beijing Zoo", "Berlin Zoo", "C01A", "Hebei",
          "Mexican wolf", "Ethiopian 471", "AWD 7672420")

# file  = the start of each result file name (e.g. SRR7107780 -> SRR7107780.het.txt)
# label = the name printed on the figure
samples <- tribble(
  ~file,                              ~label,                 ~group,
  "Dhole_SO15487_India_wild",         "India (wild)",         "Dhole",
  "Dhole_USNM587829_SDZoo",           "San Diego Zoo",        "Dhole",
  "Dhole_SAMN03168405_China_merged",  "Beijing Zoo",          "Dhole",
  "SRR8049189",                       "Berlin Zoo",           "Dhole",
  "Dhole_SAMN47341506_merged",        "C01A",                 "Dhole",
  "Dhole_SAMN62621803_merged",        "Hebei",                "Dhole",
  "ERR7672420",                       "AWD 7672420",          "African wild dog",
  "ERR7672419",                       "AWD 7672419",          "African wild dog",
  "SRR21985477",                      "Ethiopian 477",        "Ethiopian wolf",
  "SRR21985471",                      "Ethiopian 471",        "Ethiopian wolf",
  "SRR21985472",                      "Ethiopian 472",        "Ethiopian wolf",
  "SRR21985474",                      "Ethiopian 474",        "Ethiopian wolf",
  "SRR7107780",                       "Mexican wolf",         "Mexican wolf",
  "SRR8380700",                       "Isle Royale 700",      "Isle Royale wolf",
  "SRR8380710",                       "Isle Royale 710",      "Isle Royale wolf",
  "SRR8380711",                       "Isle Royale 711",      "Isle Royale wolf",
  "SRR8380720",                       "Isle Royale 720",      "Isle Royale wolf",
  "Dhole_SAMEA8718190_merged",        "Scandinavia 8492",     "Scandinavian wolf",
  "Dhole_SAMEA8718191_merged",        "Scandinavia V009511",  "Scandinavian wolf",
  "Dhole_SAMEA8718192_merged",        "Scandinavia Varg0109", "Scandinavian wolf",
  "SRR7107783",                       "Red wolf",             "Red wolf",
  "SRR7107776",                       "Great Lakes",          "Gray wolf",
  "SRR7107777",                       "India (gray wolf)",    "Gray wolf",
  "SRR7107778",                       "Iran",                 "Gray wolf",
  "SRR7107786",                       "Yellowstone 786",      "Gray wolf",
  "SRR7107787",                       "Yellowstone 787",      "Gray wolf",
  "SRR8380712",                       "Minnesota 712",        "Gray wolf",
  "SRR8380721",                       "Minnesota 721",        "Gray wolf"
)

group_colors <- c(
  "Dhole"             = "#D55E00",
  "African wild dog"  = "#E69F00",
  "Ethiopian wolf"    = "#CC79A7",
  "Mexican wolf"      = "#009E73",
  "Isle Royale wolf"  = "#0072B2",
  "Scandinavian wolf" = "#56B4E9",
  "Red wolf"          = "#882255",
  "Gray wolf"         = "#8A8A3C"
)
samples$group <- factor(samples$group, levels = names(group_colors))

show_samples <- samples %>% filter(label %in% SHOW)

for (i in 1:nrow(show_samples)) {
  animal_file  <- show_samples$file[i]
  animal_label <- show_samples$label[i]
  message("Plotting ", animal_label)

  hest_file <- file.path(HEST_DIR, paste0(animal_file, ".hEst.gz"))
  if (!file.exists(hest_file)) stop("Missing file: ", hest_file)
  het <- read_tsv(hest_file, col_types = cols(.default = "c")) %>%
    rename(CHROM = `#CHROM`) %>%
    mutate(across(c(BEGIN, END, h, hLow, hHigh), ~ suppressWarnings(as.numeric(.x))),
           chr = as.integer(substr(CHROM, 4, 9)) - 49221,
           mid_mb = (BEGIN + END) / 2 / 1e6,
           h_kb = h * 1000, low_kb = hLow * 1000, high_kb = hHigh * 1000)

  roh_list <- list()
  for (r in ROHMUS) {
    roh_file <- file.path(ROHAN_BASE, paste0("size200k_rohmu_", r), paste0(animal_file, ".mid.hmmrohl.gz"))
    if (!file.exists(roh_file)) stop("Missing file: ", roh_file)
    roh_r <- read_tsv(roh_file, col_types = "cciiii")
    roh_r$setting <- rep(paste("rohmu", r), nrow(roh_r))
    roh_list[[r]] <- roh_r
  }
  roh <- bind_rows(roh_list) %>%
    mutate(chr = as.integer(substr(CHROM, 4, 9)) - 49221,
           begin_mb = BEGIN / 1e6, end_mb = END / 1e6)

  pdf(file.path(OUT_DIR, paste0("rohan_by_chromosome_", animal_file, ".pdf")), width = 10, height = 4.5)
  for (chromosome in 1:38) {
    # repeat the heterozygosity points once per rohmu setting, so each row has them
    het_chr <- crossing(setting = paste("rohmu", ROHMUS), filter(het, chr == chromosome))
    roh_chr <- filter(roh, chr == chromosome)

    p <- ggplot(het_chr, aes(x = mid_mb, y = h_kb)) +
      geom_rect(data = roh_chr, aes(xmin = begin_mb, xmax = end_mb, ymin = -Inf, ymax = Inf),
                fill = "#e31a1c", alpha = 0.25, inherit.aes = FALSE) +
      geom_errorbar(aes(ymin = low_kb, ymax = high_kb), color = "grey75", alpha = 0.5, width = 0) +
      geom_point(color = "#1f78b4", alpha = 0.8, size = 0.6) +
      facet_grid(setting ~ .) +
      coord_cartesian(ylim = c(0, Y_MAX_KB)) +
      labs(title = paste0(animal_label, ", chromosome ", chromosome),
           x = "Position (Mb)", y = "Heterozygosity per kb (ROHan)") +
      theme_classic(base_size = 10, base_family = FONT) +
      theme(strip.background = element_blank(),
            strip.text.y = element_text(angle = 0, face = "bold"))
    print(p)
  }
  dev.off()
}
message("Done. PDFs are in ", OUT_DIR)
