#!/bin/bash
#SBATCH --job-name=depth_array
#SBATCH --account=commons
#SBATCH --partition=commons
#SBATCH --time=24:00:00
#SBATCH --mem=16G
#SBATCH --array=1-32%5
#SBATCH --mail-user=jlm21@rice.edu
#SBATCH --mail-type=ALL
#SBATCH --error=/scratch/jlm21/BisBon/logs/depth_array_%j.err
#SBATCH --output=/scratch/jlm21/BisBon/logs/depth_array_%j.out

#Exits upon a failure of a step without continuing
set -e

module load Mamba/23.11.0-0
module load Miniforge3/25.3.0-3
source $(conda info --base)/etc/profile.d/conda.sh
conda activate mosdepth_env

echo "Processing Task ${SLURM_ARRAY_TASK_ID}:"
echo "  BAM: ${INPUT_FILE}"
echo "  Output: ${OUT_PREFIX}"

#These require BAM files as inputs. I like to make a variable for the BAM directory
BAM_DIR="/scratch/jlm21/BisBon/files/bam"
#And then store the outputs in a subfolder (in this case a depth file)
OUT_DIR="${BAM_DIR}/depth"
#Since this is an array, I have a list of files with two columns 
#The first column has the file names (found in $BAM_DIR) and the 
#second column has the name I want to use in the output (just base name in case
#I want to modify window size)
FILE_LIST="${BAM_DIR}/mapq_bams.txt"

#This extracts a column (defined by cut -f) and row defined by array value 
#from FILE_LIST and stores it as a variable.
INPUT_BAM=$(sed -n "${SLURM_ARRAY_TASK_ID}p" ${FILE_LIST} | cut -f 1)
NAME=$(sed -n "${SLURM_ARRAY_TASK_ID}p" ${FILE_LIST} | cut -f 2)

#In this array, I am just running mosdepth with a window size of 100kb
#And output name is the name in $NAME followed by _cov_100kb.
mosdepth --by 100000 "${OUT_DIR}/${NAME}_cov_100kb" "${BAM_DIR}/${INPUT_BAM}"
