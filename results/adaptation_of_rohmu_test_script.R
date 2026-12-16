# rohan_het_roh_by_chromosome.R

library(tidyverse)    
library(patchwork)
library(data.table)
library(qpdf)         

setwd("~/dhole_project")   
ROHMU <- "2e-4"            # rerun with "8e-5", "1e-4", "4e-4" to compare

#I read in the mappability score first because they take the longest to load. If you need
#different mappability tracks for different individuals you will need to modify the code to load
#the correct one at the correct time.
# note: our mappability was already averaged into 100 kb windows on the cluster
#   (bedtools_mappability_100kb_v1.sh, same weighted average as the foverlaps step further down),
#   so this reads the small averaged file instead of the 1.6 GB genmap bedgraph.
mappability<-fread("qc_tracks/mappability/mappability_150_100kb.bed", header = FALSE, 
                   col.names = c("CHROM", "START", "END", "MAPPABILITY"))
#I also make a dataframe with the names because I find that to be the easiest for cycling through
#each individual I want.
lvs<-data.frame(ind=c("Dhole_SO15487_India_wild", "Dhole_USNM587829_SDZoo",
                      "Dhole_SAMN03168405_China_merged", "SRR8049189",
                      "Dhole_SAMN47341506_merged", "Dhole_SAMN62621803_merged",
                      "SRR7107780", "SRR21985471", "ERR7672420",
                      "SRR8380700", "SRR7107786", "Dhole_SAMEA8718192_merged"))

#Once you have everything else, try this one.
for(ind_num in 1:12){    # CHANGED: 12 individuals
  #Modify this for loop to include the number of individuals you are making graphs for. This will
  #draw the names from the lvs dataframe.
  ind<-lvs[ind_num,1]
  #You will definitely want to modify these filenames and directory paths.
  #I saved each chromosome pdf in an individual chromosome directory and then combined 
  #them into one pdf per individual and saved that overall one to the upper level directory.
  rohan_filename=ind     # CHANGED: our ROHan files are named by individual only
  dir_path=paste0("figures/ROHan_Graphs_200kb_rohmu", ROHMU, "/", ind, "_Chr")   # CHANGED: our folders
  dir.create(dir_path, recursive = TRUE)   # CHANGED: recursive, so the parent folder is made too
  for(i in 1:38){        # CHANGED: dogs have 38 autosomes
    #You will need to modify this for loop to include only the chromosomes you want 
    #which is likely just the autosomes.
    chromosome=i
    #Read in the heterozygosity modifying paste0() inside to include the location of the 
    #heterozygosity files. All should be in one folder.
    #I also added a new column or two so that the numbers were in megabases (mid_mb, begin_mb
    #and end_mb).
    het<-read.delim(paste0("rohan/hEst/", rohan_filename, ".hEst.gz"), header = TRUE) %>%   
      as.data.frame() %>%
      rename("CHROM" = "X.CHROM") %>%
      mutate(mid_mb = (BEGIN+END)/2/1e6)
    #Also read in the ROH file. I chose middle model.
    roh_file <- paste0("rohan/size200k_rohmu_", ROHMU, "/", rohan_filename, ".mid.hmmrohl.gz")   
    # CHANGED: an individual with no ROH (India, San Diego Zoo) has an empty ROH file, which
    #   read.delim either cannot read or reads as a table with no columns; in both cases an empty
    #   ROH table is made instead.
    roh <- tryCatch(read.delim(roh_file), error = function(e) data.frame())
    if (!"X.ROH_ID" %in% names(roh)) {
      roh <- data.frame(ROH_ID = character(), CHROM = character(), BEGIN = numeric(), END = numeric(),
                        begin_mb = numeric(), end_mb = numeric())
    } else {
    roh<-roh %>% 
      as.data.frame() %>%
      rename("ROH_ID" = "X.ROH_ID") %>%
      mutate(begin_mb = BEGIN/1e6,
             end_mb = END/1e6)
    }
    
    #I set something labelled chromosome above because I want to simply label them with 
    #numbers and not ugly chromosome names like CAW000000... so that is what this tracks.
    chrom <- unique(het$CHROM)[i]
    #Then I subset the heterozygosity and ROH tracks to include only the chromosome of interest.
    het_chr <- het %>% 
      filter(CHROM == chrom)
    roh_chr <- roh %>% 
      filter(CHROM == chrom)
    
    x_min <- 0
    x_max <- max(het_chr$END, na.rm = TRUE) / 1e6
    
    p_theta <- ggplot(het_chr, aes(x = mid_mb, y = h)) + 
      geom_rect(
        data = roh_chr,
        aes(xmin = begin_mb, xmax = end_mb, ymin = -Inf, ymax = Inf),
        fill = "#e31a1c", alpha = 0.25, inherit.aes = FALSE
      ) +
      geom_errorbar(aes(ymin = hLow, ymax = hHigh),
                    color = "grey75", alpha = 0.5, width = 0) + 
      geom_point(color = "#1f78b4", alpha = 0.8, size = 0.6) +
      coord_cartesian(xlim = c(x_min, x_max)) +
      scale_y_continuous(limits = c(0, 0.003)) +   # CHANGED: 0.003 instead of 0.015 (dhole heterozygosity is lower)
      labs(
        title = paste0(ind, " Chr", chromosome, " ROHan"),
        y = expression(paste("Heterozygosity"))
      ) +
      theme_classic() +
      theme(
        axis.title.x = element_blank(),
        axis.text.x  = element_blank(), 
        axis.title.y = element_text(angle = 45, vjust = 0.3)
      )
    
    cov <- read.delim(paste0("qc_tracks/depth/", list.files("qc_tracks/depth", pattern = ind)), header = FALSE,   
                      col.names = c("CHROM", "START", "END", "DEPTH")) %>%
      as.data.frame() %>%
      mutate(mid_mb = (START + END) / 2 / 1e6)
    
    cov_chr <- cov %>% 
      filter(CHROM == chrom)
    
    p_depth <- ggplot(cov_chr, aes(x = mid_mb, y = DEPTH)) +
      geom_area(fill = "grey60", alpha = 0.6) +
      geom_line(color = "grey30", linewidth = 0.3) +
      coord_cartesian(xlim = c(x_min, x_max)) +
      labs(
        x = "Genomic Position (Mb)",
        y = "Depth"
      ) +
      theme_classic() +
      theme(axis.title.y = element_text(angle = 45, vjust = 0.3))
    
    mapq <- read.delim(paste0("qc_tracks/mapq/", list.files("qc_tracks/mapq", pattern = ind)), header = FALSE,   
                       col.names = c("CHROM", "START", "END", "MAPQ")) %>%
      as.data.frame() %>%
      mutate(mid_mb = (START + END) / 2 / 1e6)
    
    mapq_chr <- mapq %>% 
      filter(CHROM == chrom)
    
    p_mapq <- ggplot(mapq_chr, aes(x = mid_mb, y = MAPQ)) +
      geom_line(color = "#33a02c", linewidth = 0.4) +
      geom_hline(yintercept = 30, linetype = "dashed", color = "grey50", linewidth = 0.3) +
      coord_cartesian(xlim = c(x_min, x_max), ylim = c(0, 60)) +
      labs(y = "MAPQ") +
      theme_classic() +
      theme(
        axis.title.x = element_blank(),
        axis.text.x  = element_blank(),
        axis.title.y = element_text(angle = 45, vjust = 0.3)
      )
    
    mappability_chr <-  mappability[CHROM == chrom]
    
    map_10kb_chr <- mappability_chr[, mid_mb := (START + END) / 2 / 1e6]
    
    p_mappability <- ggplot(map_10kb_chr, aes(x = mid_mb, y = MAPPABILITY)) +
      geom_area(fill = "#6a3d9a", alpha = 0.5) +
      geom_line(color = "#6a3d9a", linewidth = 0.4) +
      coord_cartesian(xlim = c(x_min, x_max), ylim = c(0, 1)) +
      scale_y_continuous(breaks = c(0, 0.5, 1)) +
      labs(y = "Mappability") +
      theme_classic() +
      theme(
        axis.title.x = element_blank(),
        axis.text.x  = element_blank(),
        axis.title.y = element_text(angle = 45, vjust = 0.3)
      )
    
    p_chr_combo <- p_theta / p_mapq / p_mappability / p_depth +
      plot_layout(heights = c(3.8, 1.2, 1.2, 1.5))
    
    p_chr_combo
    
    ggsave(filename = paste0(dir_path, "/ROHan_", ind, "_Chr", chromosome, ".pdf"),
           plot     = p_chr_combo,
           width    = 10,
           height   = 3.5,
           units    = "in"
    )
  }
  dir_path<-paste0(dir_path, "/")
  pdf_files<-paste0(dir_path, list.files(dir_path, pattern = paste0("ROHan_", ind)))
  pdf_files<-str_sort(pdf_files, numeric = TRUE)
  pdf_combine(input = pdf_files, output = paste0("figures/ROHan_Graphs_200kb_rohmu", ROHMU, "/", ind, "_combined.pdf"))   
  
}
