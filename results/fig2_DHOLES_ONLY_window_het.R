# inspired by Mooney et al. 2023, Molecular Biology and Evolution, Figure 2A :)
#   One row per dhole, each thin bar is the het of one 100 kb window (ANGSD), along chromosomes 1-38. Same y-axis for each row so heterozygosity can be compared...
#   Long gaps are thus prob runs of homozygosity.
#   Chromosomes differentiated by color

library(tidyverse)

HET_DIR <- "~/dhole_project/het_results"
OUT_DIR <- "~/dhole_project/figures"
dir.create(OUT_DIR, showWarnings = FALSE)

SHOW <- c("India (wild)", "San Diego Zoo", "Beijing Zoo", "Berlin Zoo", "C01A", "Hebei")
Y_MAX <- 3   # top of the y-axis (heterozygosity per kb); taller windows are cut off at this value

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

win_list <- list()
for (i in 1:nrow(show_samples)) {
  win_file <- file.path(HET_DIR, paste0(show_samples$file[i], ".win_het.txt"))
  if (!file.exists(win_file)) stop("Missing file: ", win_file)
  win_i <- read_table(win_file, col_names = c("chrom", "pos", "win_het"), col_types = "cdd")
  win_i$label <- show_samples$label[i]
  win_i$group <- show_samples$group[i]
  win_list[[i]] <- win_i
}
windows <- bind_rows(win_list)

windows <- windows %>%
  mutate(chr = as.integer(substr(chrom, 4, 9)) - 49221,
         odd_chr = chr %% 2 == 1,
         het_per_kb = pmin(win_het * 1000, Y_MAX),
         label = factor(label, levels = SHOW))

fig2 <- ggplot(windows, aes(x = pos / 1e6, y = het_per_kb, fill = group, alpha = odd_chr)) +
  geom_col(width = 0.1) +                                        # 0.1 Mb = one 100 kb window
  facet_grid(label ~ chr, scales = "free_x", space = "free_x", switch = "both") +
  scale_fill_manual(values = group_colors, guide = "none") +
  scale_alpha_manual(values = c("TRUE" = 1, "FALSE" = 0.35), guide = "none") +
  scale_y_continuous(limits = c(0, Y_MAX), breaks = c(0, Y_MAX)) +
  labs(x = "Chromosome", y = "Heterozygosity per kb (100 kb windows)") +
  theme_classic(base_size = 9) +
  theme(panel.spacing.x = unit(0, "pt"),
        panel.spacing.y = unit(6, "pt"),
        axis.text.x = element_blank(),
        axis.ticks.x = element_blank(),
        strip.background = element_blank(),
        strip.placement = "outside",
        strip.text.x = element_text(size = 6),
        strip.text.y.left = element_text(angle = 0, hjust = 1))
fig2

ggsave(file.path(OUT_DIR, "fig2_window_het_dholes.png"), fig2, width = 11, height = 7, dpi = 300)
ggsave(file.path(OUT_DIR, "fig2_window_het_dholes.pdf"), fig2, width = 11, height = 7)
