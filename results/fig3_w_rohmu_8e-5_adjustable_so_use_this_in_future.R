# somewhat inspired by: Robinson et al. 2019 Science Advances Figure 3B 
# their figure was F_ROH vs pedigree inbreeding but I have genome-wide heterozygoisty instead, so thought it would be interesting to just do a scatter plot and show how they are perhaps correlated
#
# however, this seems to show that canids with similar heterozygosity can differ a lot in F_ROH.
# our interpretation: ? 
#   Low het + low F_ROH = diversity lost long ago and spread evenly (i.e. small population size for a long time)
#   Low het + high F_ROH = diversity lost recently, through inbreeding

library(tidyverse)
library(ggrepel)

HET_DIR   <- "~/dhole_project/het_results"
ROHMU     <- "8e-5"    
ROHAN_DIR <- file.path("~/dhole_project/rohan", paste0("size200k_rohmu_", ROHMU))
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

samples$het_per_kb <- NA
samples$roh_pct <- NA
for (i in 1:nrow(samples)) {
  het_file <- file.path(HET_DIR, paste0(samples$file[i], ".het.txt"))
  if (!file.exists(het_file)) stop("Missing file: ", het_file)
  samples$het_per_kb[i] <- as.numeric(readLines(het_file, n = 1)) * 1000
  
  summary_file <- file.path(ROHAN_DIR, paste0(samples$file[i], ".summary.txt"))
  if (!file.exists(summary_file)) stop("Missing file: ", summary_file)
  roh_line <- grep("ROH(%)", readLines(summary_file), fixed = TRUE, value = TRUE)[1]
  roh_value <- strsplit(roh_line, "\t")[[1]][2]
  samples$roh_pct[i] <- as.numeric(strsplit(roh_value, " ")[[1]][1])
}

# deciding label only the dholes and the Mexican wolf, so the plot stays readable -  trying to label them all makes the plot look a bit of a mess lol -- suggestions for alternatives? perhaps will include a legend? ... though trying to keep color-coding overall the same.
labeled <- samples %>% filter(group == "Dhole" | label == "Mexican wolf")

fig5 <- ggplot(samples, aes(x = het_per_kb, y = roh_pct, color = group)) +
  geom_point(size = 2.8) +
  geom_text_repel(data = labeled, aes(label = label), size = 3, color = "grey20", family = FONT,
                  min.segment.length = 0, seed = 1) +
  scale_color_manual(values = group_colors, name = NULL) +
  expand_limits(x = 0, y = 0) +
  labs(x = "Genome-wide heterozygosity (per kb)",
       y = paste0("% of genome in ROH (ROHan, rohmu ", ROHMU, ")")) +  
theme_classic(base_size = 11, base_family = FONT)
print(fig5)

ggsave(file.path(OUT_DIR, paste0("fig3_roh_vs_het_rohmu_8e-5", ROHMU, ".png")), fig5, width = 7, height = 5, dpi = 300)
ggsave(file.path(OUT_DIR, paste0("fig3_roh_vs_het_rohmu_8e-5", ROHMU, ".pdf")), fig5, width = 7, height = 5)
