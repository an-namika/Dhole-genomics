#!/bin/bash
#SBATCH --job-name=mapq_array
#SBATCH --account=commons
#SBATCH --partition=commons
#SBATCH --time=24:00:00
#SBATCH --mem=32G
#SBATCH --array=1-32%5
#SBATCH --mail-user=jlm21@rice.edu
#SBATCH --mail-type=ALL
#SBATCH --error=/scratch/jlm21/BisBon/logs/mapq_array_%j.err
#SBATCH --output=/scratch/jlm21/BisBon/logs/mapq_array_%j.out

#Exits upon a failure of a step without continuing
set -e

module load Mamba/23.11.0-0
module load Miniforge3/25.3.0-3
source $(conda info --base)/etc/profile.d/conda.sh
conda activate samtools_env

BAM_DIR="/scratch/jlm21/BisBon/files/bam"
OUT_DIR="/scratch/jlm21/BisBon/files/bam/mapq"
FILE_LIST="${BAM_DIR}/mapq_bams.txt"

INPUT_BAM=$(sed -n "${SLURM_ARRAY_TASK_ID}p" ${FILE_LIST} | cut -f 1)
NAME=$(sed -n "${SLURM_ARRAY_TASK_ID}p" ${FILE_LIST} | cut -f 2)

echo "Processing Task ${SLURM_ARRAY_TASK_ID}:"
echo "  BAM: ${INPUT_FILE}"
echo "  Output: ${OUT_PREFIX}"

#All of this is just to view each BAM file, convert it to a bed file
#Set window sizes (of 100kb) and then take the average mapq within that region.
#You only really need to change the ${BAM_DIR}/${INPUT_BAM} sections and 
#Also change the window size (-w) if you want a different size
samtools view -b "${BAM_DIR}/${INPUT_BAM}" \
  | bedtools bamtobed -i stdin \
  | bedtools map \
      -a <(samtools view -H "${BAM_DIR}/${INPUT_BAM}" | awk '$1 == "@SQ" {sub("SN:", "", $2); sub("LN:", "", $3); print $2"\t"$3}' | bedtools makewindows -g stdin -w 100000) \
      -b stdin \
      -c 5 \
      -o mean \
      -null NA \
  > "${OUT_DIR}/${NAME}_mapq_100kb.bed"
