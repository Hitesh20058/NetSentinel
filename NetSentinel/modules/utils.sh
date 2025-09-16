#!/usr/bin/env bash
set -Eeuo pipefail
IFS=$'\n\t'

# shellcheck disable=SC2034
CLR_RED=$'\e[31m'; CLR_GRN=$'\e[32m'; CLR_YLW=$'\e[33m'; CLR_CYN=$'\e[36m'; CLR_RST=$'\e[0m'

log()   { printf '%s[%s]%s %s\n' "$CLR_CYN" "$(date +'%F %T')" "$CLR_RST" "$*" | tee -a "$NS_LOGS/ns.log"; }
ok()    { printf '%s[OK]%s %s\n'   "$CLR_GRN" "$CLR_RST" "$*"; }
warn()  { printf '%s[WARN]%s %s\n' "$CLR_YLW" "$CLR_RST" "$*" | tee -a "$NS_LOGS/ns.log"; }
err()   { printf '%s[ERR]%s %s\n'  "$CLR_RED" "$CLR_RST" "$*" | tee -a "$NS_LOGS/ns.log" >&2; }

require_cmd() {
  for c in "$@"; do command -v "$c" >/dev/null 2>&1 || { err "Missing command: $c"; exit 1; }; done
}

mkout() { mkdir -p "$NS_DATA_RAW" "$NS_DATA_PROCESSED" "$NS_REPORTS" "$NS_LOGS"; }

ua_curl() {
  local url="$1" out="$2" try=0
  while (( try <= NS_RETRY )); do
    if curl -fsSL --max-time "$NS_TIMEOUT" -A "$NS_USER_AGENT" "$url" -o "$out"; then
      sleep "$NS_SLEEP"; return 0
    fi
    try=$((try+1)); sleep 1
  done
  return 1
}

safe_name() { echo "$1" | tr -cd '[:alnum:]_-.@' | tr '/ ' '__'; }

sha1() { sha1sum | cut -d' ' -f1; }

# VERY basic extractors (language/locale-agnostic-ish)
extract_emails()   { grep -Eio '[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}' || true; }
extract_phones()   { grep -Eio '(?:\+?\d{1,3}[-.\s]?)?(?:\(?\d{3,4}\)?[-.\s]?)?\d{3,4}[-.\s]?\d{3,4}' | grep -E '.{7,}' || true; }
extract_locations(){ grep -Eio '(?:location|lives in|from|based in)[: ]+[A-Za-z ,.-]+' || true; }
extract_handles()  { grep -Eio '@[A-Za-z0-9_]{2,}' | sort -u || true; }

# Token-ish secrets in text
detect_tokens()    { grep -Eio '(AKIA[0-9A-Z]{16}|AIza[0-9A-Za-z\-_]{35}|ghp_[0-9A-Za-z]{36}|EAACEdEose0cBA[0-9A-Za-z]+|xox[baprs]-[0-9A-Za-z-]{10,})' || true; }

# Normalize text: lowercase, remove punctuation, collapse spaces
normalize_text()   { tr 'A-Z' 'a-z' | tr -cd '[:alnum:][:space:]' | tr -s ' '; }

# Jaccard similarity of word sets (%)
jaccard_similarity() {
  # usage: jaccard_similarity <fileA> <fileB>  -> echoes 0-100
  local A="$1" B="$2"
  local tmpA tmpB
  tmpA=$(mktemp); tmpB=$(mktemp)
  tr ' ' '\n' <"$A" | sort -u >"$tmpA"
  tr ' ' '\n' <"$B" | sort -u >"$tmpB"
  local inter=$(comm -12 "$tmpA" "$tmpB" | wc -l)
  local union=$(comm -3 "$tmpA" "$tmpB" | wc -l)
  rm -f "$tmpA" "$tmpB"
  if (( union == 0 )); then echo 0; else
    awk -v i="$inter" -v u="$union" 'BEGIN { printf "%.0f\n", (i/u)*100 }'
  fi
}

# Risk scoring helper
risk_score() {
  local emails="$1" phones="$2" locs="$3" employer="$4" handles="$5" exifgps="$6" photos="$7"
  local score=0
  (( emails>0 ))   && score=$((score+WEIGHT_EMAIL))
  (( phones>0 ))   && score=$((score+WEIGHT_PHONE))
  (( locs>0 ))     && score=$((score+WEIGHT_LOCATION))
  (( employer>0 )) && score=$((score+WEIGHT_EMPLOYER))
  (( handles>2 ))  && score=$((score+WEIGHT_LINKED_HANDLES))
  (( exifgps>0 ))  && score=$((score+WEIGHT_EXIF_GPS))
  (( photos>10 ))  && score=$((score+WEIGHT_PUBLIC_PHOTOS))
  echo "$score"
}
