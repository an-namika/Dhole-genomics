#!/bin/bash
#SBATCH --job-name=mappability_100kb
#SBATCH --account=commons
#SBATCH --partition=commons
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=1
#SBATCH --mem=8G
#SBATCH --time=04:00:00
#SBATCH --output=/scratch/ak308/Dholes/output/mappability_100kb_%j.out
#SBATCH --error=/scratch/ak308/Dholes/output/mappability_100kb_%j.err

# Averages genmap's per-position mappability (genmap_150.bedgraph, ~1.6 GB) into the 100 kb
# windows as the depth and MAPQ tracks, so smaller file...
# accomplishes smae thing as data.table/foverlaps step in template: average is weighted by how many bp of each window every mappability value covers 
#columns: chromosome, window start, window end, mean mappability (0-1)

source $(conda info --base)/etc/profile.d/conda.sh
conda activate samtools_env      # has bedtools

REF_FAI=/scratch/ak308/Dholes/00_alignment/reference/GCF_011100685.1_UU_Cfam_GSD_1.0_genomic.fna.fai
MAP_DIR=/scratch/ak308/Dholes/03_qc_tracks/mappability
READ_LENGTH=150

cut -f 1,2 ${REF_FAI} > ${MAP_DIR}/genome.txt
bedtools makewindows -g ${MAP_DIR}/genome.txt -w 100000 > ${MAP_DIR}/windows_100kb.bed

# window by window: mean = sum(mappability x overlap bp) / sum(overlap bp)
bedtools intersect -a ${MAP_DIR}/windows_100kb.bed -b ${MAP_DIR}/genmap_${READ_LENGTH}.bedgraph \
    -wo -sorted -g ${MAP_DIR}/genome.txt \
  | awk 'BEGIN { OFS = "\t" }
         { window = $1 OFS $2 OFS $3
           if (window != previous && previous != "") { print previous, weighted / bp; weighted = 0; bp = 0 }
           weighted += $7 * $8; bp += $8; previous = window }
         END { if (previous != "") print previous, weighted / bp }' \
  > ${MAP_DIR}/mappability_${READ_LENGTH}_100kb.bed

rm ${MAP_DIR}/windows_100kb.bed ${MAP_DIR}/genome.txt
echo "Windows written: $(wc -l < ${MAP_DIR}/mappability_${READ_LENGTH}_100kb.bed)"
ls -lh ${MAP_DIR}/mappability_${READ_LENGTH}_100kb.bed
