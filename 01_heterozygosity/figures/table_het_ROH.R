# Yay! Love summary tables to make results less overwhelming lol. Two CSV tables.
#   table_het_summary.csv  one row per canid, w genome-wide heterozygosity, window summaries, and
#                          the EXPLORATORY window-based ROH (runs of >= MIN_RUN_WINDOWS windows in
#                          a row below LOW_HET), notably this is notttt ROHan's ROH
#   table_roh_runs.csv     one row per exploratory ROH run
#   For ROHan's results and alignment statistics, make sure to see results_all_v1.tsv in results_summary/,
#   made on the cluster by results_summary_all.sh.

library(tidyverse)

HET_DIR <- "~/dhole_project/het_results"
OUT_DIR <- "~/dhole_project/figures"
dir.create(OUT_DIR, showWarnings = FALSE)

WIN_SIZE        <- 100000    # window size used in ANGSD (bp)
LOW_HET         <- 0.00005   # a window below this heterozygosity counts as "near zero"
MIN_RUN_WINDOWS <- 10        # at least this many near-zero windows in a row = candidate ROH (1 Mb)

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

samples$depth <- c(8.35, 9.28, 16.39, 18.15, 64.88, 41.57,       # dholes
                   42.88, 43.04,                                # African wild dogs
                   40.34, 36.05, 35.29, 36.84,                  # Ethiopian wolves
                   23.42,                                       # Mexican wolf
                   25.19, 24.10, 24.23, 24.80,                  # Isle Royale wolves
                   29.88, 32.23, 33.10,                         # Scandinavian wolves
                   25.97,                                       # red wolf
                   24.24, 24.72, 26.44, 25.61, 23.88, 24.38, 23.79)  # gray wolves

samples$het <- NA
win_list <- list()
for (i in 1:nrow(samples)) {
  het_file <- file.path(HET_DIR, paste0(samples$file[i], ".het.txt"))
  win_file <- file.path(HET_DIR, paste0(samples$file[i], ".win_het.txt"))
  if (!file.exists(het_file)) stop("Missing file: ", het_file)
  if (!file.exists(win_file)) stop("Missing file: ", win_file)
  samples$het[i] <- as.numeric(readLines(het_file, n = 1))
  win_i <- read_table(win_file, col_names = c("chrom", "pos", "win_het"), col_types = "cdd")
  win_i$label <- samples$label[i]
  win_list[[i]] <- win_i
}
windows <- bind_rows(win_list) %>%
  mutate(chr = as.integer(substr(chrom, 4, 9)) - 49221) %>%
  arrange(label, chr, pos)

roh_runs <- windows %>%
  group_by(label, chr) %>%
  mutate(low = win_het < LOW_HET,
         new_run = low != lag(low, default = FALSE) | pos - lag(pos, default = -Inf) != WIN_SIZE,
         run_id = cumsum(new_run)) %>%
  group_by(label, chr, run_id) %>%
  summarise(low = first(low), n_windows = n(),
            start = min(pos) - WIN_SIZE / 2, end = max(pos) + WIN_SIZE / 2, .groups = "drop") %>%
  filter(low, n_windows >= MIN_RUN_WINDOWS) %>%
  mutate(length_mb = (end - start) / 1e6) %>%
  select(label, chr, start, end, length_mb)

window_summary <- windows %>%
  group_by(label) %>%
  summarise(n_windows = n(),
            genome_mb = n() * WIN_SIZE / 1e6,
            pct_windows_near_zero = 100 * mean(win_het < LOW_HET),
            median_window_het = median(win_het))

roh_summary <- roh_runs %>%
  group_by(label) %>%
  summarise(n_roh = n(), roh_mb = sum(length_mb))

summary_table <- samples %>%
  select(label, group, depth, het) %>%
  left_join(window_summary, by = "label") %>%
  left_join(roh_summary, by = "label") %>%
  mutate(n_roh = replace_na(n_roh, 0),
         roh_mb = replace_na(roh_mb, 0),
         f_roh = roh_mb / genome_mb) %>%
  arrange(group, het)

write_csv(summary_table, file.path(OUT_DIR, "table_het_summary.csv"))
write_csv(roh_runs, file.path(OUT_DIR, "table_roh_runs.csv"))
print(summary_table %>% select(label, group, depth, het, pct_windows_near_zero, n_roh, roh_mb, f_roh),
      n = Inf)
