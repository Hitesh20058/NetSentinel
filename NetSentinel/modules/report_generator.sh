#!/usr/bin/env bash
set -Eeuo pipefail
source "config/config.sh"
source "modules/utils.sh"

# generate_report
generate_report() {
  mkout
  local out="$NS_REPORTS/report_$(date +%s).html"
  local now; now=$(date)

  # compile stats
  local profiles count_profiles high_risk
  profiles=("$NS_DATA_PROCESSED"/*.csv)
  count_profiles=$(ls "$NS_DATA_PROCESSED"/*.csv 2>/dev/null | wc -l || echo 0)
  high_risk=$(awk -F',' 'NR>1 && $11>=60 {c++} END{print c+0}' "$NS_DATA_PROCESSED"/*.csv 2>/dev/null || echo 0)

  {
    cat <<HTML
<!doctype html><html><head>
<meta charset="utf-8"><title>NetSentinel Report</title>
<style>
 body{font-family:system-ui,-apple-system,Segoe UI,Roboto,Arial; margin:24px;}
 h1,h2{margin:0 0 8px}
 .card{border:1px solid #ddd; border-radius:12px; padding:16px; margin:12px 0;}
 code,pre{background:#f7f7f7; padding:6px 8px; border-radius:8px; display:block; white-space:pre-wrap;}
 table{border-collapse:collapse; width:100%}
 th,td{border:1px solid #ccc; padding:8px; text-align:left;}
 .pill{display:inline-block; padding:2px 8px; border-radius:999px; background:#eee; margin-right:6px}
</style></head><body>
<h1>NetSentinel Report</h1>
<div class="card">
  <div><span class="pill">Generated:</span> $now</div>
  <div><span class="pill">Profiles analyzed:</span> $count_profiles</div>
  <div><span class="pill">High risk (≥60):</span> $high_risk</div>
</div>
HTML

    # Profiles table
    echo '<h2>Profiles</h2><div class="card"><table><tr><th>Platform</th><th>Target</th><th>Risk</th><th>Emails</th><th>Phones</th><th>Locations</th></tr>'
    for f in "$NS_DATA_PROCESSED"/*.csv; do
      [[ -e "$f" ]] || continue
      awk -F',' 'NR>1 { printf("<tr><td>%s</td><td>%s</td><td><b>%s</b></td><td>%s</td><td>%s</td><td>%s</td></tr>\n",$1,$2,$11,$3,$4,$5) }' "$f"
    done
    echo '</table></div>'

    # Sockpuppet graph if exists
    sp_png=$(ls "$NS_REPORTS"/sockpuppets_*.png 2>/dev/null | head -n1 || true)
    sp_dot=$(ls "$NS_REPORTS"/sockpuppets_*.dot 2>/dev/null | head -n1 || true)
    if [[ -n "$sp_png" || -n "$sp_dot" ]]; then
      echo '<h2>Sockpuppet Clusters</h2><div class="card">'
      [[ -n "$sp_png" ]] && echo "<img src=\"$(basename "$sp_png")\" style=\"max-width:100%;border:1px solid #ccc;border-radius:8px\"/>"
      [[ -n "$sp_dot" ]] && echo "<pre>$(sed -e 's/&/\&amp;/g;s/</\&lt;/g' "$sp_dot")</pre>"
      echo '</div>'
    fi

    # Hashtag graphs
    for hpng in "$NS_REPORTS"/hashtag_*.png; do
      [[ -e "$hpng" ]] || continue
      echo '<h2>Hashtag Spread</h2><div class="card">'
      echo "<img src=\"$(basename "$hpng")\" style=\"max-width:100%;border:1px solid #ccc;border-radius:8px\"/>"
      echo '</div>'
    done

    # Leaks
    lcsv=$(ls "$NS_REPORTS"/leaks_*.csv 2>/dev/null | head -n1 || true)
    if [[ -n "$lcsv" ]]; then
      echo '<h2>Leak Findings</h2><div class="card"><pre>'
      tail -n +1 "$lcsv" | sed -e 's/&/\&amp;/g;s/</\&lt;/g'
      echo '</pre></div>'
    fi

    echo "</body></html>"
  } > "$out"

  ok "Report → $out"
}

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
  generate_report "$@"
fi
