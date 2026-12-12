#for each animal, heterozygosity across the whole genome vs. heterozygosity
#   outside its runs of homozygosity (ROH), drawn as two points joined by a line (a "slope chart"),
#   one panel per species or population.
#
# How the numbers are made (both from the same ANGSD 100 kb windows, so they are comparable):
#   whole genome = mean heterozygosity of all windows
#   outside ROH  = mean heterozygosity of windows whose centre is NOT inside a ROHan ROH

# Packages:      install.packages(c("tidyverse", "ggrepel"))
# Output:        fig_het_whole_vs_outside_roh_rohmu<ROHMU>.png and .pdf, .csv of the #s

library(tidyverse)
library(ggrepel)

HET_DIR   <- "~/dhole_project/het_results"
ROHMU     <- "2e-4"    # ROHan setting: "2e-4" (main) or "8e-5" (conservative)
ROHAN_DIR <- file.path("~/dhole_project/rohan", paste0("size200k_rohmu_", ROHMU))
OUT_DIR   <- "~/dhole_project/figures"
dir.create(OUT_DIR, showWarnings = FALSE)
FONT <- "serif"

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

# One color per group, used the same way in every figure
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

results <- tibble()
for (i in 1:nrow(samples)) {
  win_file <- file.path(HET_DIR, paste0(samples$file[i], ".win_het.txt"))
  roh_file <- file.path(ROHAN_DIR, paste0(samples$file[i], ".mid.hmmrohl.gz"))
  if (!file.exists(win_file)) stop("Missing file: ", win_file)
  if (!file.exists(roh_file)) stop("Missing file: ", roh_file)

  # window file columns: chromosome, window centre position, heterozygosity
  windows <- read_table(win_file, col_names = c("chrom", "pos", "win_het"), col_types = "cdd")
  windows$window_id <- 1:nrow(windows)

  # ROHan columns: #ROH_ID  CHROM  BEGIN  END  ROH_LENGTH  VALIDATED_SITES
  roh <- read_tsv(roh_file, col_types = "cciiii")
  # an animal with no ROH (e.g. India) has a completely empty file: make an empty table instead
  if (!"CHROM" %in% names(roh)) roh <- tibble(CHROM = character(), BEGIN = integer(), END = integer())

  # windows whose centre falls between the start and end of an ROH on the same chromosome
  windows_in_roh <- inner_join(windows, roh, by = join_by(chrom == CHROM, between(pos, BEGIN, END)))
  outside <- windows %>% filter(!window_id %in% windows_in_roh$window_id)

  results <- bind_rows(results, tibble(
    label = samples$label[i],
    group = samples$group[i],
    measure = c("Whole genome", "Outside ROH"),
    het_per_kb = c(mean(windows$win_het), mean(outside$win_het)) * 1000,
    pct_windows_in_roh = 100 * n_distinct(windows_in_roh$window_id) / nrow(windows)
  ))
}
results$measure <- factor(results$measure, levels = c("Whole genome", "Outside ROH"))

summary_table <- results %>%
  pivot_wider(names_from = measure, values_from = het_per_kb) %>%
  mutate(ratio_outside_to_whole = `Outside ROH` / `Whole genome`)
print(summary_table, n = Inf)
write_csv(summary_table, file.path(OUT_DIR, paste0("het_whole_vs_outside_roh_rohmu", ROHMU, ".csv")))

# label each dhole at the right-hand end of its line
dhole_labels <- results %>% filter(group == "Dhole", measure == "Outside ROH")

fig <- ggplot(results, aes(x = measure, y = het_per_kb, group = label, color = group)) +
  geom_line(linewidth = 0.6) +
  geom_point(size = 2) +
  geom_text_repel(data = dhole_labels, aes(label = label), color = "grey20", family = FONT,
                  size = 2.8, nudge_x = 0.35, direction = "y", hjust = 0,
                  min.segment.length = 0, seed = 1) +
  facet_wrap(~ group, nrow = 2) +
  scale_color_manual(values = group_colors, guide = "none") +
  scale_x_discrete(expand = expansion(add = c(0.3, 0.9))) +   # room on the right for labels
  expand_limits(y = 0) +
  labs(x = NULL, y = "Mean heterozygosity per kb (100 kb windows)",
       title = paste0("ROH from ROHan, rohmu ", ROHMU)) +
  theme_classic(base_size = 10, base_family = FONT) +
  theme(strip.background = element_blank(),
        strip.text = element_text(face = "bold"),
        panel.grid.major.y = element_line(color = "grey92"),
        axis.text.x = element_text(size = 8))
print(fig)

ggsave(file.path(OUT_DIR, paste0("fig_het_whole_vs_outside_roh_rohmu", ROHMU, ".png")),
       fig, width = 10, height = 6, dpi = 300)
ggsave(file.path(OUT_DIR, paste0("fig_het_whole_vs_outside_roh_rohmu", ROHMU, ".pdf")),
       fig, width = 10, height = 6)
