library(tidyverse)

HET_DIR <- "~/dhole_project/het_results"
OUT_DIR <- "~/dhole_project/figures"
dir.create(OUT_DIR, showWarnings = FALSE)
FONT <- "serif"

samples <- tribble(
  ~file,                              ~label,                 ~group,              ~status,
  "Dhole_SO15487_India_wild",         "India (wild)",         "Dhole",             "Wild",
  "Dhole_USNM587829_SDZoo",           "San Diego Zoo",        "Dhole",             "Captive",
  "Dhole_SAMN03168405_China_merged",  "Beijing Zoo",          "Dhole",             "Captive",
  "SRR8049189",                       "Berlin Zoo",           "Dhole",             "Captive",
  "Dhole_SAMN47341506_merged",        "C01A",                 "Dhole",             "Unknown",
  "Dhole_SAMN62621803_merged",        "Hebei",                "Dhole",             "Unknown",
  "ERR7672420",                       "AWD 7672420",          "African wild dog",  "Wild",
  "ERR7672419",                       "AWD 7672419",          "African wild dog",  "Wild",
  "SRR21985477",                      "Ethiopian 477",        "Ethiopian wolf",    "Wild",
  "SRR21985471",                      "Ethiopian 471",        "Ethiopian wolf",    "Wild",
  "SRR21985472",                      "Ethiopian 472",        "Ethiopian wolf",    "Wild",
  "SRR21985474",                      "Ethiopian 474",        "Ethiopian wolf",    "Wild",
  "SRR7107780",                       "Mexican wolf",         "Mexican wolf",      "Captive",
  "SRR8380700",                       "Isle Royale 700",      "Isle Royale wolf",  "Wild",
  "SRR8380710",                       "Isle Royale 710",      "Isle Royale wolf",  "Wild",
  "SRR8380711",                       "Isle Royale 711",      "Isle Royale wolf",  "Wild",
  "SRR8380720",                       "Isle Royale 720",      "Isle Royale wolf",  "Wild",
  "Dhole_SAMEA8718190_merged",        "Scandinavia 8492",     "Scandinavian wolf", "Wild",
  "Dhole_SAMEA8718191_merged",        "Scandinavia V009511",  "Scandinavian wolf", "Wild",
  "Dhole_SAMEA8718192_merged",        "Scandinavia Varg0109", "Scandinavian wolf", "Wild",
  "SRR7107783",                       "Red wolf",             "Red wolf",          "Captive",
  "SRR7107776",                       "Great Lakes",          "Gray wolf",         "Wild",
  "SRR7107777",                       "India (gray wolf)",    "Gray wolf",         "Wild",
  "SRR7107778",                       "Iran",                 "Gray wolf",         "Wild",
  "SRR7107786",                       "Yellowstone 786",      "Gray wolf",         "Wild",
  "SRR7107787",                       "Yellowstone 787",      "Gray wolf",         "Wild",
  "SRR8380712",                       "Minnesota 712",        "Gray wolf",         "Wild",
  "SRR8380721",                       "Minnesota 721",        "Gray wolf",         "Wild"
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

status_shapes <- c("Wild" = 16, "Captive" = 17, "Unknown" = 1)

samples$het_per_kb <- NA
for (i in 1:nrow(samples)) {
  het_file <- file.path(HET_DIR, paste0(samples$file[i], ".het.txt"))
  if (!file.exists(het_file)) stop("Missing file: ", het_file)
  samples$het_per_kb[i] <- as.numeric(readLines(het_file, n = 1)) * 1000
}

label_order <- samples %>% arrange(het_per_kb) %>% pull(label)
samples$label <- factor(samples$label, levels = label_order)

figS4 <- ggplot(samples, aes(x = het_per_kb, y = label, color = group, shape = status)) +
  geom_point(size = 3, stroke = 1) +
  facet_grid(group ~ ., scales = "free_y", space = "free_y", switch = "y") +
  scale_color_manual(values = group_colors, guide = "none") +   # the group names are on the left
  scale_shape_manual(values = status_shapes, name = NULL) +
  expand_limits(x = 0) +
  labs(x = "Genome-wide heterozygosity (per kb)", y = NULL) +
  theme_classic(base_size = 11, base_family = FONT) +
  theme(strip.background = element_blank(),
        strip.placement = "outside",
        strip.text.y.left = element_text(angle = 0, hjust = 1, face = "bold"),
        axis.ticks.y = element_blank(),
        panel.grid.major.x = element_line(color = "grey92"),
        legend.position = "top")
print(figS4)

ggsave(file.path(OUT_DIR, "figS4_het_wild_captive.png"), figS4, width = 7, height = 8, dpi = 300)
ggsave(file.path(OUT_DIR, "figS4_het_wild_captive.pdf"), figS4, width = 7, height = 8)
