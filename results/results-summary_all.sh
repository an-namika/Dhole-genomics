# total canids = 28!!
# only reads existing files
# i'm interested in the results:
#   alignment  : % mapped, % properly paired (samtools flagstat), % duplicates (Picard)
#   depth/sex  : mean depth after dedup, chrX depth, X:genome ratio, sex call
#   ANGSD      : genome-wide heterozygosity (autosomes); 100 kb windows: count, mean, median,
#                % of windows near zero, longest run of consecutive near-zero windows
#   ROHan      : for rohmu 2e-4 and 8e-5: ROH % (95% CI), theta outside ROH, number of ROH,
#                total ROH length, Mb in 0.2-1 / 1-10 / >10 Mb ROH, longest ROH

#!/bin/bash
#SBATCH --job-name=results_summary
#SBATCH --account=commons
#SBATCH --partition=commons
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=1
#SBATCH --mem=4G
#SBATCH --time=01:00:00
#SBATCH --output=/scratch/ak308/Dholes/output/results_summary_all_v1_%j.out
#SBATCH --error=/scratch/ak308/Dholes/output/results_summary_all_v1_%j.err

BASE=/scratch/ak308/Dholes
HETDIR=${BASE}/01_heterozygosity/dedup_autosomes
ROHANDIR=${BASE}/02_rohan
DEPTHDIR=${BASE}/00_alignment/depth
ALIGNDIR=${BASE}/00_alignment
OUTDIR=${BASE}/results_summary
ROHMUS=(2e-4 8e-5)
LOW_HET=0.00005        # a 100 kb window below this counts as "near zero"
WIN_SIZE=100000

mkdir -p ${OUTDIR}
OUT=${OUTDIR}/results_all_v1.tsv
LOG=${OUTDIR}/files_used_v1.txt
: > ${LOG}

SAMPLES=$(cat <<'EOF'
Dhole_SO15487_India_wild|India (wild)|Dhole
Dhole_USNM587829_SDZoo|San Diego Zoo|Dhole
SAMN03168405|Beijing Zoo|Dhole
SRR8049189|Berlin Zoo|Dhole
SAMN47341506|C01A|Dhole
SAMN62621803|Hebei|Dhole
ERR7672420|AWD 7672420|African wild dog
ERR7672419|AWD 7672419|African wild dog
SRR21985477|Ethiopian 477|Ethiopian wolf
SRR21985471|Ethiopian 471|Ethiopian wolf
SRR21985472|Ethiopian 472|Ethiopian wolf
SRR21985474|Ethiopian 474|Ethiopian wolf
SRR7107780|Mexican wolf|Mexican wolf
SRR8380700|Isle Royale 700|Isle Royale wolf
SRR8380710|Isle Royale 710|Isle Royale wolf
SRR8380711|Isle Royale 711|Isle Royale wolf
SRR8380720|Isle Royale 720|Isle Royale wolf
SAMEA8718190|Scandinavia 8492|Scandinavian wolf
SAMEA8718191|Scandinavia V009511|Scandinavian wolf
SAMEA8718192|Scandinavia Varg0109|Scandinavian wolf
SRR7107783|Red wolf|Red wolf
SRR7107776|Great Lakes|Gray wolf
SRR7107777|India (gray wolf)|Gray wolf
SRR7107778|Iran|Gray wolf
SRR7107786|Yellowstone 786|Gray wolf
SRR7107787|Yellowstone 787|Gray wolf
SRR8380712|Minnesota 712|Gray wolf
SRR8380721|Minnesota 721|Gray wolf
EOF
)

pick() {
  local files="$1"
  [ -z "$files" ] && return
  local f
  f=$(echo "$files" | grep -i dedup | head -1); [ -n "$f" ] && { echo "$f"; return; }
  f=$(echo "$files" | grep -i merged | head -1); [ -n "$f" ] && { echo "$f"; return; }
  echo "$files" | head -1
}
na() { [ -z "$1" ] && echo NA || echo "$1"; }

FLAGSTATS=$(find ${ALIGNDIR} -type f -iname "*flagstat*" 2>/dev/null)
METRICS=$(find ${ALIGNDIR} -type f \( -iname "*metrics*" -o -iname "*markdup*.txt" \) 2>/dev/null)

HEADER="label\tgroup\tfile_name\tpct_mapped\tpct_properly_paired\tpct_duplicates\tdepth_dedup\tdepth_chrX\tX_genome_ratio\tsex_call\thet_genomewide\thet_per_kb\twin_n\twin_mean_per_kb\twin_median_per_kb\tpct_win_near_zero\tlongest_near_zero_run_Mb"
for R in "${ROHMUS[@]}"; do
  HEADER="${HEADER}\tROH_pct_${R}\tROH_CI_${R}\ttheta_outside_${R}\tN_ROH_${R}\tS_ROH_Mb_${R}\tMb_0.2-1_${R}\tMb_1-10_${R}\tMb_gt10_${R}\tlongest_ROH_Mb_${R}"
done
echo -e "${HEADER}" > ${OUT}

while IFS='|' read -r ID LABEL GROUP; do
  [ -z "$ID" ] && continue
  echo "== ${LABEL} (${ID})" >> ${LOG}

  HETFILE=$(ls ${HETDIR}/*.het.txt 2>/dev/null | grep -F "$ID")
  if [ $(echo "$HETFILE" | grep -c .) -gt 1 ]; then
    echo "   WARNING: more than one .het.txt matches; using the merged/dedup one:" >> ${LOG}
    echo "$HETFILE" | sed 's/^/      /' >> ${LOG}
  fi
  HETFILE=$(pick "$HETFILE")
  FILE=$(basename "${HETFILE}" .het.txt)
  echo "   het:       ${HETFILE:-NOT FOUND}" >> ${LOG}

  FS=$(pick "$(echo "$FLAGSTATS" | grep -F "$ID")")
  MAPPED=NA; PROPER=NA
  if [ -n "$FS" ]; then
    MAPPED=$(grep -m1 -E "[0-9] mapped \(" "$FS" | sed -E 's/.*\(([0-9.]+)%.*/\1/')
    PROPER=$(grep -m1 "properly paired (" "$FS" | sed -E 's/.*\(([0-9.]+)%.*/\1/')
  fi
  echo "   flagstat:  ${FS:-NOT FOUND}" >> ${LOG}

  MF=$(pick "$(echo "$METRICS" | grep -F "$ID")")
  DUP=NA
  if [ -n "$MF" ]; then
    DUP=$(awk -F'\t' '/^## METRICS CLASS/{getline; for(i=1;i<=NF;i++) if($i=="PERCENT_DUPLICATION") c=i;
                       getline; if(c) printf "%.2f", $c*100; exit}' "$MF")
  fi
  echo "   picard:    ${MF:-NOT FOUND}" >> ${LOG}

  DFILES=$(ls ${DEPTHDIR}/* 2>/dev/null | grep -F "$ID")
  GD=$(pick "$(echo "$DFILES" | grep average_depth | grep -v chrX)")
  XD=$(pick "$(echo "$DFILES" | grep chrX)")
  DEPTH=NA; XDEPTH=NA; RATIO=NA; SEX=NA
  [ -n "$GD" ] && DEPTH=$(head -1 "$GD" | awk '{printf "%.2f", $1}')
  [ -n "$XD" ] && XDEPTH=$(head -1 "$XD" | awk '{printf "%.2f", $1}')
  if [ "$DEPTH" != NA ] && [ "$XDEPTH" != NA ]; then
    read RATIO SEX < <(awk -v g="$DEPTH" -v x="$XDEPTH" 'BEGIN{r=x/g;
      s=(r<0.65)?"male":((r>0.85)?"female":"ambiguous"); printf "%.2f %s", r, s}')
  fi
  echo "   depth:     ${GD:-NOT FOUND}" >> ${LOG}
  echo "   chrX:      ${XD:-NOT FOUND}" >> ${LOG}

  HET=NA; HETKB=NA
  if [ -n "$HETFILE" ]; then
    HET=$(head -1 "$HETFILE" | awk '{print $1}')
    HETKB=$(awk -v h="$HET" 'BEGIN{printf "%.3f", h*1000}')
  fi

  WIN="NA\tNA\tNA\tNA\tNA"
  WF=${HETDIR}/${FILE}.win_het.txt
  if [ -n "$FILE" ] && [ -s "$WF" ]; then
    MED=$(awk '{print $3}' "$WF" | sort -g | awk '{v[NR]=$1} END{m=(NR%2)?v[(NR+1)/2]:(v[NR/2]+v[NR/2+1])/2; print m}')
    WIN=$(sort -k1,1 -k2,2n "$WF" | awk -v low="$LOW_HET" -v w="$WIN_SIZE" -v med="$MED" '
      { n++; s+=$3
        if ($3 < low) { z++; run = ($1==pc && $2-pp==w && prevlow) ? run+1 : 1; if (run>best) best=run; prevlow=1 }
        else { prevlow=0; run=0 }
        pc=$1; pp=$2 }
      END { printf "%d\t%.3f\t%.3f\t%.2f\t%.1f", n, s/n*1000, med*1000, 100*z/n, best*w/1e6 }')
  fi
  echo "   windows:   $([ -s "$WF" ] && echo "$WF" || echo "NOT FOUND")" >> ${LOG}

  ROW="${LABEL}\t${GROUP}\t$(na "$FILE")\t$(na "$MAPPED")\t$(na "$PROPER")\t$(na "$DUP")\t${DEPTH}\t${XDEPTH}\t${RATIO}\t${SEX}\t${HET}\t${HETKB}\t${WIN}"

  for R in "${ROHMUS[@]}"; do
    SUM=${ROHANDIR}/size200k_rohmu_${R}/${FILE}.summary.txt
    ROHL=${ROHANDIR}/size200k_rohmu_${R}/${FILE}.mid.hmmrohl.gz
    PCT=NA; CI=NA; THETA=NA; ROHSTATS="NA\tNA\tNA\tNA\tNA\tNA"
    if [ -n "$FILE" ] && [ -s "$SUM" ]; then
      ROHLINE=$(grep -m1 'ROH(%)' "$SUM" | cut -f2)                # e.g. 72.8971 (72.8462,74.164)
      PCT=$(echo "$ROHLINE" | awk '{print $1}')
      CI=$(echo "$ROHLINE" | awk '{print $2}' | tr -d '()' | tr ',' '-')
      THETA=$(grep -m1 'theta outside' "$SUM" | cut -f2 | awk '{print $1}')
    fi
    if [ -n "$FILE" ] && [ -s "$ROHL" ]; then
      # columns: #ROH_ID CHROM BEGIN END ROH_LENGTH VALIDATED_SITES
      ROHSTATS=$(zcat "$ROHL" | awk -F'\t' '!/^#/ && NF>=5 {
          L=$5/1e6; n++; s+=L; if(L>mx) mx=L
          if (L<1) a+=L; else if (L<10) b+=L; else c+=L }
        END { printf "%d\t%.1f\t%.1f\t%.1f\t%.1f\t%.1f", n, s, a, b, c, mx }')
    fi
    echo "   ROHan ${R}: $([ -s "$SUM" ] && echo "$SUM" || echo "summary NOT FOUND")" >> ${LOG}
    ROW="${ROW}\t$(na "$PCT")\t$(na "$CI")\t$(na "$THETA")\t${ROHSTATS}"
  done

  echo -e "${ROW}" >> ${OUT}
done <<< "$SAMPLES"

if command -v column >/dev/null; then
  column -t -s $'\t' ${OUT} > ${OUTDIR}/results_all_v1_readable.txt
else
  cp ${OUT} ${OUTDIR}/results_all_v1_readable.txt
fi

awk -F'\t' 'NR==1 { for(i=1;i<=NF;i++) col[$i]=i; next }
  { g=$2; if (!(g in n)) names[++k]=g; n[g]++
    if ($col["het_per_kb"]!="NA") { h[g]+=$col["het_per_kb"]; nh[g]++
      if (!(g in lo) || $col["het_per_kb"]<lo[g]) lo[g]=$col["het_per_kb"]
      if (!(g in hi) || $col["het_per_kb"]>hi[g]) hi[g]=$col["het_per_kb"] }
    if ($col["ROH_pct_2e-4"]!="NA") { r2[g]+=$col["ROH_pct_2e-4"]; nr2[g]++ }
    if ($col["ROH_pct_8e-5"]!="NA") { r8[g]+=$col["ROH_pct_8e-5"]; nr8[g]++ } }
  END { printf "%-20s %3s  %-20s %-17s %-17s\n", "group", "n", "het per kb (range)", "mean ROH% 2e-4", "mean ROH% 8e-5"
        for (i=1;i<=k;i++) { g=names[i]
          het_txt = nh[g] ? sprintf("%.3f (%.3f-%.3f)", h[g]/nh[g], lo[g], hi[g]) : "NA"
          printf "%-20s %3d  %-20s %-17s %-17s\n", g, n[g], het_txt,
                 (nr2[g]?sprintf("%.1f",r2[g]/nr2[g]):"NA"), (nr8[g]?sprintf("%.1f",r8[g]/nr8[g]):"NA") } }' \
  ${OUT} > ${OUTDIR}/results_by_group_v1.txt

echo "Done. Results in ${OUTDIR}:"
ls -1 ${OUTDIR}
grep -c "NOT FOUND" ${LOG} | xargs -I{} echo "{} lines in files_used_v1.txt say NOT FOUND (check these)."
