#!/usr/bin/env bash
set -Eeuo pipefail
source "config/config.sh"
source "modules/utils.sh"

# analyze_profile <platform> <url_or_file> [--offline]
analyze_profile() {
  mkout
  local platform="$1" target="$2" mode="${3:-}"

  local base=$(safe_name "$platform")
  local name=$(safe_name "$target")
  local raw="$NS_DATA_RAW/${base}_${name}.txt"

  if [[ "$mode" == "--offline" && -f "$target" ]]; then
    cp "$target" "$raw"
    ok "Using offline file: $target"
  else
    log "Fetching $platform => $target"
    ua_curl "$target" "$raw" || { err "Fetch failed: $target"; return 1; }
  fi

  # Extract fields
  local emails phones locs handles employer tokens
  emails=$(cat "$raw" | extract_emails | sort -u)
  phones=$(cat "$raw" | extract_phones | sort -u)
  locs=$(cat "$raw" | extract_locations | sort -u)
  handles=$(cat "$raw" | extract_handles | sort -u)
  tokens=$(cat "$raw" | detect_tokens | sort -u)

  # naive employer/bio cue
  employer=$(grep -Eio '(works at|employer|company)[: ]+[A-Za-z0-9 .,&-]+' "$raw" || true)

  # image count (rough)
  local photos
  photos=$(grep -Eo '<img |"image"' "$raw" | wc -l | tr -d ' ')

  # EXIF GPS? (only if images were downloaded separately; here we default 0)
  local exifgps=0

  local c_emails c_phones c_locs c_handles c_employer c_tokens
  c_emails=$(printf "%s\n" "$emails" | sed '/^$/d' | wc -l || true)
  c_phones=$(printf "%s\n" "$phones" | sed '/^$/d' | wc -l || true)
  c_locs=$(printf "%s\n" "$locs"   | sed '/^$/d' | wc -l || true)
  c_handles=$(printf "%s\n" "$handles"| sed '/^$/d' | wc -l || true)
  c_employer=$(printf "%s\n" "$employer"| sed '/^$/d' | wc -l || true)
  c_tokens=$(printf "%s\n" "$tokens"| sed '/^$/d' | wc -l || true)

  local score
  score=$(risk_score "$c_emails" "$c_phones" "$c_locs" "$c_employer" "$c_handles" "$exifgps" "$photos")

  # Save CSV
  local out="$NS_DATA_PROCESSED/${base}_${name}.csv"
  {
    echo "platform,target,emails,phones,locations,handles,tokens,employer,photos,exif_gps,risk_score"
    printf '%s,%s,"%s","%s","%s","%s","%s","%s",%s,%s,%s\n' \
      "$platform" "$target" \
      "$(echo "$emails"   | tr '\n' ';')" \
      "$(echo "$phones"   | tr '\n' ';')" \
      "$(echo "$locs"     | tr '\n' ';')" \
      "$(echo "$handles"  | tr '\n' ';')" \
      "$(echo "$tokens"   | tr '\n' ';')" \
      "$(echo "$employer" | tr '\n' ';')" \
      "$photos" "$exifgps" "$score"
  } > "$out"

  ok "Analyzed → $out (risk: $score)"
}

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
  analyze_profile "$@"
fi
