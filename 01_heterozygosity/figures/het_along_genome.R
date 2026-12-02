library(tidyverse)

HET_DIR <- "~/dhole_project/het_results"
OUT_DIR <- "~/dhole_project/figures"
dir.create(OUT_DIR, showWarnings = FALSE)
FONT <- "serif"

WIN_SIZE        <- 100000    # window size used in ANGSD (bp)
LOW_HET         <- 0.00005   # a window below this heterozygosity counts as "near zero"
MIN_RUN_WINDOWS <- 10        # at least this many near-zero windows in a row = candidate ROH (1 Mb)

SHOW <- c("India (wild)", "San Diego Zoo", "Beijing Zoo", "Berlin Zoo", "C01A", "Hebei",
          "Mexican wolf", "Great Lakes")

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
  win_list[[i]] <- win_i
}

windows <- bind_rows(win_list) %>%
  mutate(chr = as.integer(substr(chrom, 4, 9)) - 49221,
         het_per_kb = win_het * 1000,
         label = factor(label, levels = SHOW)) %>%
  arrange(label, chr, pos)

roh_runs <- windows %>%
  group_by(label, chr) %>%
  mutate(low = win_het < LOW_HET,
         new_run = low != lag(low, default = FALSE) | pos - lag(pos, default = -Inf) != WIN_SIZE,
         run_id = cumsum(new_run)) %>%
  group_by(label, chr, run_id) %>%
  summarise(low = first(low), n_windows = n(),
            start = min(pos) - WIN_SIZE / 2, end = max(pos) + WIN_SIZE / 2, .groups = "drop") %>%
  filter(low, n_windows >= MIN_RUN_WINDOWS)

y_top <- quantile(windows$het_per_kb, 0.995)   # hide the top 0.5% of windows so rows are readable

fig <- ggplot(windows, aes(x = pos / 1e6, y = het_per_kb)) +
  geom_rect(data = roh_runs, aes(xmin = start / 1e6, xmax = end / 1e6, ymin = -Inf, ymax = Inf),
            inherit.aes = FALSE, fill = "firebrick", alpha = 0.25) +
  geom_point(aes(color = chr %% 2 == 1), size = 0.15, alpha = 0.6) +
  facet_grid(label ~ chr, scales = "free_x", space = "free_x", switch = "both") +
  scale_color_manual(values = c("TRUE" = "grey25", "FALSE" = "steelblue"), guide = "none") +
  coord_cartesian(ylim = c(0, y_top)) +
  labs(x = "Chromosome", y = "Heterozygosity per kb (100 kb windows)",
       caption = paste0("Red shading: exploratory ROH (at least ", MIN_RUN_WINDOWS,
                        " windows in a row below ", LOW_HET * 1000, " per kb)")) +
  theme_classic(base_size = 9, base_family = FONT) +
  theme(panel.spacing.x = unit(0, "pt"),
        panel.spacing.y = unit(4, "pt"),
        axis.text.x = element_blank(),
        axis.ticks.x = element_blank(),
        strip.background = element_blank(),
        strip.placement = "outside",
        strip.text.x = element_text(size = 6),
        strip.text.y.left = element_text(angle = 0, hjust = 1))
print(fig)

fig_height <- 1 + 0.9 * length(SHOW)
ggsave(file.path(OUT_DIR, "fig_het_along_genome.png"), fig, width = 12, height = fig_height, dpi = 300)
ggsave(file.path(OUT_DIR, "fig_het_along_genome.pdf"), fig, width = 12, height = fig_height)
