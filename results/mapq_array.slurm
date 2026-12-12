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

---

#!/bin/bash
#SBATCH --job-name=mapq_100kb
#SBATCH --account=commons
#SBATCH --partition=long
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=2
#SBATCH --mem=16G
#SBATCH --time=2-23:00:00
#SBATCH --array=1-28%5
#SBATCH --output=/scratch/ak308/Dholes/output/mapq_100kb_%A_%a.out
#SBATCH --error=/scratch/ak308/Dholes/output/mapq_100kb_%A_%a.err

source $(conda info --base)/etc/profile.d/conda.sh
conda activate samtools_env      # needs samtools and bedtools

BAM_DIR=/scratch/ak308/Dholes/00_alignment/dedup_bams
OUT_DIR=/scratch/ak308/Dholes/03_qc_tracks/mapq
mkdir -p ${OUT_DIR}

SAMPLES=(Dhole_SO15487_India_wild Dhole_USNM587829_SDZoo Dhole_SAMN03168405_China_merged
         SRR8049189 Dhole_SAMN47341506_merged Dhole_SAMN62621803_merged
         ERR7672420 ERR7672419
         SRR21985477 SRR21985471 SRR21985472 SRR21985474
         SRR7107780
         SRR8380700 SRR8380710 SRR8380711 SRR8380720
         Dhole_SAMEA8718190_merged Dhole_SAMEA8718191_merged Dhole_SAMEA8718192_merged
         SRR7107783
         SRR7107776 SRR7107777 SRR7107778 SRR7107786 SRR7107787 SRR8380712 SRR8380721)

SAMPLE=${SAMPLES[$((SLURM_ARRAY_TASK_ID - 1))]}
BAM=${BAM_DIR}/${SAMPLE}.dedup.bam
if [ ! -f "${BAM}" ]; then echo "BAM not found: ${BAM}"; exit 1; fi
echo "Task ${SLURM_ARRAY_TASK_ID}: ${SAMPLE}"

GENOME=${OUT_DIR}/${SAMPLE}.genome
samtools view -H ${BAM} | awk '$1 == "@SQ" {sub("SN:", "", $2); sub("LN:", "", $3); print $2"\t"$3}' > ${GENOME}
WINDOWS=${OUT_DIR}/${SAMPLE}.windows_100kb.bed
bedtools makewindows -g ${GENOME} -w 100000 > ${WINDOWS}

bedtools bamtobed -i ${BAM} \
  | bedtools map -a ${WINDOWS} -b stdin -g ${GENOME} -c 5 -o mean -null NA \
  > ${OUT_DIR}/${SAMPLE}_mapq_100kb.bed

rm ${WINDOWS} ${GENOME}
echo "Done: ${OUT_DIR}/${SAMPLE}_mapq_100kb.bed"
