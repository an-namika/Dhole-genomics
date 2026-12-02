#the spread of 100 kb window heterozygosity (ANGSD) within each canid, as a violin (the shape of the spread) with a small box plot inside (median and middle 50%)

library(tidyverse)

HET_DIR <- "~/dhole_project/het_results"
OUT_DIR <- "~/dhole_project/figures"
dir.create(OUT_DIR, showWarnings = FALSE)
FONT <- "serif"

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

win_list <- list()
for (i in 1:nrow(samples)) {
  win_file <- file.path(HET_DIR, paste0(samples$file[i], ".win_het.txt"))
  if (!file.exists(win_file)) stop("Missing file: ", win_file)
  win_i <- read_table(win_file, col_names = c("chrom", "pos", "win_het"), col_types = "cdd")
  win_i$label <- samples$label[i]
  win_i$group <- samples$group[i]
  win_list[[i]] <- win_i
}
windows <- bind_rows(win_list) %>%
  mutate(het_per_kb = win_het * 1000)

label_order <- windows %>%
  group_by(label) %>%
  summarise(median_het = median(het_per_kb)) %>%
  arrange(median_het) %>%
  pull(label)
windows$label <- factor(windows$label, levels = label_order)

x_top <- quantile(windows$het_per_kb, 0.995)   # hide the top 0.5% of windows so shapes are readable

fig <- ggplot(windows, aes(x = het_per_kb, y = label, fill = group)) +
  geom_violin(scale = "width", linewidth = 0.2) +
  geom_boxplot(width = 0.15, outlier.shape = NA, fill = "white", linewidth = 0.3) +
  facet_grid(group ~ ., scales = "free_y", space = "free_y", switch = "y") +
  scale_fill_manual(values = group_colors, guide = "none") +
  coord_cartesian(xlim = c(0, x_top)) +
  labs(x = "Window heterozygosity per kb (100 kb windows)", y = NULL) +
  theme_classic(base_size = 10, base_family = FONT) +
  theme(strip.background = element_blank(),
        strip.placement = "outside",
        strip.text.y.left = element_text(angle = 0, hjust = 1, face = "bold"),
        axis.ticks.y = element_blank())
print(fig)

ggsave(file.path(OUT_DIR, "fig_window_het_distribution.png"), fig, width = 7.5, height = 8, dpi = 300)
ggsave(file.path(OUT_DIR, "fig_window_het_distribution.pdf"), fig, width = 7.5, height = 8)
