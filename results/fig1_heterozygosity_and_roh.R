# inspried by Robinson et al. 2019, Science Advances, Figure 3A :)
# note-to-self: change from previous version which had a weird "NA" bucket that was putting short ROH in//wasn't sure but also flagged as potentially ROH:
# classify/count 0.2 Mb now in the shortest class 

#   L panel:  genome-wide heterozygosity (ANGSD) for each canid, from left & R panel: total length of runs of homozygosity (ROHan, rohmu 2e-4), split into three length classes.
#    sorted by heterozygosity, highest at the top
#
# (Robinson et al's shortest length class was 0.1-1 Mb, but ROHan used 200 kb windows, so it can't find ROH shorter than 0.2 Mb so shortest defined here is  0.2-1 Mb 

library(tidyverse)
library(patchwork)

HET_DIR   <- "~/dhole_project/het_results"
ROHAN_DIR <- "~/dhole_project/rohan/size200k_rohmu_2e-4"
OUT_DIR   <- "~/dhole_project/figures"
dir.create(OUT_DIR, showWarnings = FALSE)

FONT_SIZE  <- 10    # axis titles and legends (points)
NAME_SIZE  <- 8     # animal names between the panels (points)
BAR_WIDTH  <- 0.7   # bar thickness; 1 = bars touch, smaller = thinner
FIG_WIDTH  <- 9     # saved figure size, in inches
FIG_HEIGHT <- 8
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

# these are the ROH length classes, short (light) to long (dark)
roh_colors <- c("0.2-1 Mb" = "#E3C28F", "1-10 Mb" = "#C9782E", ">10 Mb" = "#8E2C2C")

samples$het <- NA
for (i in 1:nrow(samples)) {
  het_file <- file.path(HET_DIR, paste0(samples$file[i], ".het.txt"))
  if (!file.exists(het_file)) stop("Missing file: ", het_file)
  samples$het[i] <- as.numeric(readLines(het_file, n = 1))
}
samples$het_per_kb <- samples$het * 1000

# remember the ROHan columns: #ROH_ID  CHROM  BEGIN  END  ROH_LENGTH  VALIDATED_SITES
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
  summarise(roh_gb = sum(length_mb) / 1000, .groups = "drop")

label_order <- samples %>% arrange(het) %>% pull(label)
samples$label    <- factor(samples$label, levels = label_order)
roh_totals$label <- factor(roh_totals$label, levels = label_order)

het_plot <- ggplot(samples, aes(x = het_per_kb, y = label, fill = group)) +
  geom_col(width = BAR_WIDTH) +
  scale_x_reverse() +                               # bars grow to the left
  scale_y_discrete(position = "right") +            # names sit between the two panels
  scale_fill_manual(values = group_colors, name = NULL) +
  guides(fill = guide_legend(ncol = 2)) +              # group legend in two columns
  labs(x = "Heterozygosity (per kb)", y = NULL) +
  theme_classic(base_size = FONT_SIZE, base_family = FONT) +
  theme(axis.text.y = element_text(hjust = 0.5, size = NAME_SIZE, color = "black"),
        axis.ticks.y = element_blank(),
        legend.position = "bottom")

roh_plot <- ggplot(roh_totals, aes(x = roh_gb, y = label, fill = class)) +
  geom_col(width = BAR_WIDTH, position = position_stack(reverse = TRUE)) +
  scale_y_discrete(limits = label_order) +          # same rows as the left panel, incl. 0 ROH
  scale_fill_manual(values = roh_colors, name = "ROH length") +
  labs(x = "ROH length sum (Gb)", y = NULL) +
  theme_classic(base_size = FONT_SIZE, base_family = FONT) +
  theme(axis.text.y = element_blank(),
        axis.ticks.y = element_blank(),
        legend.position = "inside",                    
        legend.position.inside = c(0.97, 0.97),
        legend.justification = c(1, 1))

fig1 <- het_plot + roh_plot
print(fig1)   

ggsave(file.path(OUT_DIR, "fig1_het_and_roh_new_font.png"), fig1, width = FIG_WIDTH, height = FIG_HEIGHT, dpi = 300)
ggsave(file.path(OUT_DIR, "fig1_het_and_roh_new_font.pdf"), fig1, width = FIG_WIDTH, height = FIG_HEIGHT)
