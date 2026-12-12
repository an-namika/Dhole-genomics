#!/bin/bash
#SBATCH --job-name=genmap
#SBATCH --account=commons
#SBATCH --partition=commons
#SBATCH --time=24:00:00
#SBATCH --cpus-per-task=16
#SBATCH --mem=32G
#SBATCH --mail-user=jlm21@rice.edu
#SBATCH --mail-type=ALL
#SBATCH --error=/scratch/jlm21/BisBon/logs/genmap%j.err
#SBATCH --output=/scratch/jlm21/BisBon/logs/genmap%j.out

#Exits upon a failure of a step without continuing
set -e

module load Mamba/23.11.0-0
module load Miniforge3/25.3.0-3
source $(conda info --base)/etc/profile.d/conda.sh
conda activate genmap_env

REF_GENOME="/scratch/jlm21/BisBon/files/RefGenome"

# 1. Index reference genome
genmap index -F ${REF_GENOME}/GCA_963879515.1_ETH_BisBon1_genomic.fna \
	-I ${REF_GENOME}/genmap_index

# 2. Calculate mappability for read length K=100 with E=2 mismatches
# Mappability is based on read length. If paired-end, just use the length of one of the reads.
# It isn't perfect, but it is okay.
# -K is the length and -E is the number of errors accepted
genmap map -K 151 -E 3 -I ${REF_GENOME}/genmap_index -O ${REF_GENOME}/genmap_151 -bg -T 16
genmap map -K 150 -E 3 -I ${REF_GENOME}/genmap_index -O ${REF_GENOME}/genmap_150 -bg -T 16
genmap map -K 125 -E 3 -I ${REF_GENOME}/genmap_index -O ${REF_GENOME}/genmap_125 -bg -T 16
genmap map -K 100 -E 2 -I ${REF_GENOME}/genmap_index -O ${REF_GENOME}/genmap_100 -bg -T 16
genmap map -K 76 -E 2 -I ${REF_GENOME}/genmap_index -O ${REF_GENOME}/genmap_076 -bg -T 16

# 3. Filter for unmappable sites (mappability < 1.0) and output a BED file
awk '$4 < 1.0 {print $1"\t"$2"\t"$3}' ${REF_GENOME}/genmap_151.bedgraph \
  | bedtools merge -i - > ${REF_GENOME}/unmappable_mask_151.bed
awk '$4 < 1.0 {print $1"\t"$2"\t"$3}' ${REF_GENOME}/genmap_150.bedgraph \
  | bedtools merge -i - > ${REF_GENOME}/unmappable_mask_150.bed
awk '$4 < 1.0 {print $1"\t"$2"\t"$3}' ${REF_GENOME}/genmap_125.bedgraph \
  | bedtools merge -i - > ${REF_GENOME}/unmappable_mask_125.bed
awk '$4 < 1.0 {print $1"\t"$2"\t"$3}' ${REF_GENOME}/genmap_100.bedgraph \
  | bedtools merge -i - > ${REF_GENOME}/unmappable_mask_100.bed
awk '$4 < 1.0 {print $1"\t"$2"\t"$3}' ${REF_GENOME}/genmap_076.bedgraph \
  | bedtools merge -i - > ${REF_GENOME}/unmappable_mask_076.bed

-------------------


#!/bin/bash
#SBATCH --job-name=genmap
#SBATCH --account=commons
#SBATCH --partition=commons
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=16
#SBATCH --mem=64G
#SBATCH --time=24:00:00
#SBATCH --output=/scratch/ak308/Dholes/output/genmap_%j.out
#SBATCH --error=/scratch/ak308/Dholes/output/genmap_%j.err

# Mappability of the reference genome (adapted from the genmap.slurm template)

source $(conda info --base)/etc/profile.d/conda.sh
conda activate genmap_env        # needs genmap and bedtools

REF_GENOME=""
OUT_DIR=/scratch/ak308/Dholes/03_qc_tracks/mappability
mkdir -p ${OUT_DIR}

if [ -z "${REF_GENOME}" ] || [ ! -f "${REF_GENOME}" ]; then
  echo "Set REF_GENOME to the reference FASTA before running (now: '${REF_GENOME}')"; exit 1
fi

if [ ! -d ${OUT_DIR}/genmap_index ]; then
  genmap index -F ${REF_GENOME} -I ${OUT_DIR}/genmap_index
fi

genmap map -K 150 -E 3 -I ${OUT_DIR}/genmap_index -O ${OUT_DIR}/genmap_150 -bg -T ${SLURM_CPUS_PER_TASK}
genmap map -K 100 -E 2 -I ${OUT_DIR}/genmap_index -O ${OUT_DIR}/genmap_100 -bg -T ${SLURM_CPUS_PER_TASK}

for K in 150 100; do
  awk '$4 < 1.0 {print $1"\t"$2"\t"$3}' ${OUT_DIR}/genmap_${K}.bedgraph \
    | bedtools merge -i - > ${OUT_DIR}/unmappable_mask_${K}.bed
done

echo "Done. Files in ${OUT_DIR}"

