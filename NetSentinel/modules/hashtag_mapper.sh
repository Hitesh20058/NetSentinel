#!/usr/bin/env bash
set -Eeuo pipefail
source "config/config.sh"
source "modules/utils.sh"

# hashtag_map <platform> <keyword_or_hashtag> <url_or_file1> [url_or_file2 ...]
# Provide a few search result pages or offline files; we parse timestamps and users.
hashtag_map() {
  mkout
  local platform="$1"; shift
  local tag="$1"; shift

  local timeline="$NS_REPORTS/hashtag_${platform}_$(safe_name "$tag")_$(date +%s).csv"
  echo "timestamp,user,excerpt,source" > "$timeline"

  for src in "$@"; do
    local raw
    raw="$NS_DATA_RAW/$(safe_name "$platform")_$(safe_name "$tag")_$(safe_name "$src").txt"
    if [[ -f "$src" ]]; then cp "$src" "$raw"; else ua_curl "$src" "$raw" || continue; fi

    # naive extraction: timestamp-like strings + @handles + snippet lines
    # (replace with site-specific selectors as needed)
    local user excerpt
    user=$(grep -Eo '@[A-Za-z0-9_]+' "$raw" | head -n1 || true)
    # timestamp candidates
    grep -Eoi '([0-9]{4}-[0-9]{2}-[0-9]{2}[ T][0-9]{2}:[0-9]{2}(:[0-9]{2})?|[A-Za-z]{3,9} [0-9]{1,2}, [0-9]{4})' "$raw" | head -n10 | \
    while read -r ts; do
      excerpt=$(grep -Eo ".{0,40}$(echo "$tag" | sed 's/[^^]/[&]/g; s/\^/\\^/g').{0,40}" "$raw" | head -n1 | tr '\n' ' ' | sed 's/"/'\''/g')
      printf '%s,%s,"%s",%s\n' "$ts" "${user:-unknown}" "${excerpt:-...}" "$(basename "$raw")" >> "$timeline"
    done
  done

  # Normalize timestamps by sorting heuristically
  sort -t, -k1,1 "$timeline" -o "$timeline"
  ok "Timeline → $timeline"

  # Build DOT (chain by time)
  local dot="$NS_REPORTS/hashtag_${platform}_$(safe_name "$tag").dot"
  {
    echo "digraph spread {"
    echo "  rankdir=LR; node [shape=box, style=rounded];"
    awk -F',' 'NR>1 {print $1,$2}' "$timeline" | while read -r ts user; do
      echo "  \"${ts}\\n${user}\";"
    done
    # edges time->next
    awk -F',' 'NR>1 {print $1"|"$2}' "$timeline" | sed '1!G;h;$!d' >/dev/null # noop to silence shellcheck
    awk -F',' 'NR>1 {print NR,$1,$2}' "$timeline" | \
    while read -r n ts user; do
      prev=$((n-1))
      if (( prev >= 2 )); then
        p_ts=$(awk -F',' -v p="$prev" 'NR==p {print $1}' "$timeline")
        p_ur=$(awk -F',' -v p="$prev" 'NR==p {print $2}' "$timeline")
        echo "  \"${p_ts}\\n${p_ur}\" -> \"${ts}\\n${user}\";"
      fi
    done
    echo "}"
  } > "$dot"

  if command -v dot >/dev/null 2>&1; then
    png="${dot%.dot}.png"
    dot -Tpng "$dot" -o "$png" && ok "Spread graph → $png"
  else
    warn "graphviz not found; DOT saved → $dot"
  fi
}

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
  hashtag_map "$@"
fi
