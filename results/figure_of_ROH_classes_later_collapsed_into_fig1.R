library(tidyverse)

ROHAN_DIR <- "~/dhole_project/rohan/size200k_rohmu_2e-4"
OUT_DIR   <- "~/dhole_project/figures"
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

roh_colors <- c("0.2-1 Mb" = "#E3C28F", "1-10 Mb" = "#C9782E", ">10 Mb" = "#8E2C2C")

roh_list <- list()
for (i in 1:nrow(samples)) {
  roh_file <- file.path(ROHAN_DIR, paste0(samples$file[i], ".mid.hmmrohl.gz"))
  if (!file.exists(roh_file)) stop("Missing file: ", roh_file)
  roh_i <- read_tsv(roh_file, col_types = "cciiii")
  roh_i$label <- rep(samples$label[i], nrow(roh_i))
  roh_list[[i]] <- roh_i
}
roh <- bind_rows(roh_list)

roh <- roh %>%
  mutate(length_mb = ROH_LENGTH / 1e6,
         class = cut(length_mb, breaks = c(0, 1, 10, Inf),      # anything under 1 Mb is "0.2-1 Mb"
                     labels = names(roh_colors), right = FALSE))
  
roh_totals <- roh %>%
  group_by(label, class) %>%
  summarise(roh_gb = sum(length_mb) / 1000, .groups = "drop") %>%
  left_join(samples %>% select(label, group), by = "label")

no_roh <- samples %>%
  filter(!label %in% roh_totals$label) %>%
  transmute(label, class = factor(">10 Mb", levels = names(roh_colors)), roh_gb = 0, group)
roh_totals <- bind_rows(roh_totals, no_roh)

label_order <- roh_totals %>%
  group_by(label) %>%
  summarise(total = sum(roh_gb)) %>%
  arrange(total) %>%
  pull(label)
roh_totals$label <- factor(roh_totals$label, levels = label_order)

fig3 <- ggplot(roh_totals, aes(x = roh_gb, y = label, fill = class)) +
  geom_col(width = 0.7, position = position_stack(reverse = TRUE)) +
  facet_grid(group ~ ., scales = "free_y", space = "free_y", switch = "y") +
  scale_fill_manual(values = roh_colors, name = "ROH length") +
  labs(x = "Length of the genome in ROH (Gb)", y = NULL) +
  theme_classic(base_size = 10, base_family = FONT) +
  theme(strip.background = element_blank(),
        strip.placement = "outside",
        strip.text.y.left = element_text(angle = 0, hjust = 1, face = "bold"),
        axis.ticks.y = element_blank())
fig3

ggsave(file.path(OUT_DIR, "fig3_roh_classes.png"), fig3, width = 8, height = 8, dpi = 300)
ggsave(file.path(OUT_DIR, "fig3_roh_classes.pdf"), fig3, width = 8, height = 8)
