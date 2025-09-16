#!/usr/bin/env bash
set -Eeuo pipefail
source "config/config.sh"
source "modules/utils.sh"

# sockpuppet_detect <processed_csv_dir> [threshold]
sockpuppet_detect() {
  mkout
  local dir="${1:-$NS_DATA_PROCESSED}"
  local thr="${2:-$SOCKPUPPET_SIM_THRESHOLD}"

  local tmpdir
  tmpdir=$(mktemp -d)
  log "Building normalized corpora from CSVs in $dir"

  # Build per-profile text (emails+locations+handles+employer+tokens as a proxy for writing style; add raw dump if available)
  for f in "$dir"/*.csv; do
    [[ -e "$f" ]] || continue
    local id
    id=$(basename "$f" .csv)
    # columns: platform,target,emails,phones,locations,handles,tokens,employer,photos,exif_gps,risk_score
    awk -F',' 'NR>1 {print $3,$5,$6,$7,$8}' "$f" | tr -d '"' | normalize_text >"$tmpdir/$id.txt"
  done

  local pairs="$NS_REPORTS/sockpuppets_pairs_$(date +%s).csv"
  echo "profile_a,profile_b,similarity_percent" > "$pairs"

  shopt -s nullglob
  files=("$tmpdir"/*.txt)
  for ((i=0; i<${#files[@]}; i++)); do
    for ((j=i+1; j<${#files[@]}; j++)); do
      A="${files[$i]}"; B="${files[$j]}"
      sim=$(jaccard_similarity "$A" "$B")
      if (( sim >= thr )); then
        printf '%s,%s,%s\n' "$(basename "$A" .txt)" "$(basename "$B" .txt)" "$sim" >> "$pairs"
        ok "Pair: $(basename "$A" .txt) ↔ $(basename "$B" .txt) ($sim%%)"
      fi
    done
  done

  # DOT graph
  local dot="$NS_REPORTS/sockpuppets_$(date +%s).dot"
  {
    echo "graph sockpuppets {"
    echo "  node [shape=ellipse, style=filled, fillcolor=lightgray];"
    tail -n +2 "$pairs" | while IFS=, read -r a b s; do
      echo "  \"$a\" -- \"$b\" [label=\"$s%\", penwidth=$(awk -v s="$s" 'BEGIN{print 1+(s/30)}')];"
    done
    echo "}"
  } > "$dot"

  if command -v dot >/dev/null 2>&1; then
    png="${dot%.dot}.png"
    dot -Tpng "$dot" -o "$png" && ok "Graph → $png"
  else
    warn "graphviz not found; DOT saved → $dot"
  fi

  rm -rf "$tmpdir"
  ok "Sockpuppet detection complete. Pairs → $pairs"
}

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
  sockpuppet_detect "$@"
fi
