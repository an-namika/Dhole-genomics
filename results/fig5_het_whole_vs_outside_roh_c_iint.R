
library(tidyverse)
library(ggrepel)

HET_DIR   <- "~/dhole_project/het_results"
ROHMU     <- "2e-4"    # ROHan setting - change this to run again :)
ROHAN_DIR <- file.path("~/dhole_project/rohan", paste0("size200k_rohmu_", ROHMU))
OUT_DIR   <- "~/dhole_project/figures"
dir.create(OUT_DIR, showWarnings = FALSE)
FONT <- "serif"
N_BOOT <- 1000     # # of bootstrap resamples for the error bars
set.seed(1)        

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

results <- tibble()
for (i in 1:nrow(samples)) {
  win_file <- file.path(HET_DIR, paste0(samples$file[i], ".win_het.txt"))
  roh_file <- file.path(ROHAN_DIR, paste0(samples$file[i], ".mid.hmmrohl.gz"))
  if (!file.exists(win_file)) stop("Missing file: ", win_file)
  if (!file.exists(roh_file)) stop("Missing file: ", roh_file)

  windows <- read_table(win_file, col_names = c("chrom", "pos", "win_het"), col_types = "cdd")
  windows$window_id <- 1:nrow(windows)

  roh <- read_tsv(roh_file, col_types = "cciiii")
  if (!"CHROM" %in% names(roh)) roh <- tibble(CHROM = character(), BEGIN = integer(), END = integer())

  windows_in_roh <- inner_join(windows, roh, by = join_by(chrom == CHROM, between(pos, BEGIN, END)))
  outside <- windows %>% filter(!window_id %in% windows_in_roh$window_id)

  windows <- windows %>% mutate(chr = as.integer(substr(chrom, 4, 9)) - 49221,
                                outside_roh = !window_id %in% windows_in_roh$window_id)
  per_chr <- windows %>%
    group_by(chr) %>%
    summarise(whole_sum = sum(win_het), whole_n = n(),
              outside_sum = sum(win_het[outside_roh]), outside_n = sum(outside_roh))

  boot_whole <- numeric(N_BOOT)
  boot_outside <- numeric(N_BOOT)
  for (b in 1:N_BOOT) {
    picked <- per_chr[sample(1:nrow(per_chr), nrow(per_chr), replace = TRUE), ]
    boot_whole[b]   <- sum(picked$whole_sum) / sum(picked$whole_n)
    boot_outside[b] <- sum(picked$outside_sum) / sum(picked$outside_n)
  }

  results <- bind_rows(results, tibble(
    label = samples$label[i],
    group = samples$group[i],
    measure = c("Whole genome", "Outside ROH"),
    het_per_kb = c(mean(windows$win_het), mean(outside$win_het)) * 1000,
    lower = c(quantile(boot_whole, 0.025), quantile(boot_outside, 0.025)) * 1000,
    upper = c(quantile(boot_whole, 0.975), quantile(boot_outside, 0.975)) * 1000,
    pct_windows_in_roh = 100 * n_distinct(windows_in_roh$window_id) / nrow(windows)
  ))
}
results$measure <- factor(results$measure, levels = c("Whole genome", "Outside ROH"))

summary_table <- results %>%
  pivot_wider(names_from = measure, values_from = c(het_per_kb, lower, upper)) %>%
  mutate(ratio_outside_to_whole = `het_per_kb_Outside ROH` / `het_per_kb_Whole genome`)
print(summary_table, n = Inf)
write_csv(summary_table, file.path(OUT_DIR, paste0("het_whole_vs_outside_roh_rohmu", ROHMU, ".csv")))

dhole_labels <- results %>% filter(group == "Dhole", measure == "Outside ROH")

fig <- ggplot(results, aes(x = measure, y = het_per_kb, group = label, color = group)) +
  geom_line(linewidth = 0.6) +
  geom_errorbar(aes(ymin = lower, ymax = upper), width = 0.08, linewidth = 0.4) +   # 95% CI
  geom_point(size = 2) +
  geom_text_repel(data = dhole_labels, aes(label = label), color = "grey20", family = FONT,
                  size = 2.8, nudge_x = 0.35, direction = "y", hjust = 0,
                  min.segment.length = 0, seed = 1) +
  facet_wrap(~ group, nrow = 2) +
  scale_color_manual(values = group_colors, guide = "none") +
  scale_x_discrete(expand = expansion(add = c(0.3, 0.9))) +   # room on the right for labels
  expand_limits(y = 0) +
  labs(x = NULL, y = "Mean heterozygosity per kb (100 kb windows)",
       title = paste0("ROH from ROHan, rohmu ", ROHMU),
       caption = "Error bars: 95% confidence intervals from 1,000 bootstrap resamples of chromosomes") +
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
