#!/usr/bin/env bash
set -Eeuo pipefail
source "config/config.sh"
source "modules/utils.sh"

# leak_scan <dir_with_images_or_text> 
leak_scan() {
  mkout
  local root="${1:-.}"
  [[ -f "$KEYWORDS_FILE" ]] || { err "Missing $KEYWORDS_FILE"; exit 1; }

  local out="$NS_REPORTS/leaks_$(date +%s).csv"
  echo "path,match_type,match_value" > "$out"

  # 1) Text files
  while IFS= read -r -d '' f; do
    while read -r kw; do
      [[ -z "$kw" ]] && continue
      if grep -Eiq -- "$kw" "$f"; then
        hit=$(grep -Ein -- "$kw" "$f" | head -n1 | cut -d: -f1-2)
        printf '%s,text,"%s"\n' "$f" "$hit" >> "$out"
      fi
    done < "$KEYWORDS_FILE"

    # token-like secrets
    toks=$(grep -Eo '(AKIA[0-9A-Z]{16}|AIza[0-9A-Za-z\-_]{35}|ghp_[0-9A-Za-z]{36}|xox[baprs]-[0-9A-Za-z-]{10,})' "$f" || true)
    [[ -n "$toks" ]] && printf '%s,token,"%s"\n' "$f" "$(echo "$toks" | tr '\n' ';')" >> "$out"
  done < <(find "$root" -type f -iname '*.txt' -print0)

  # 2) Images (strings & EXIF)
  while IFS= read -r -d '' img; do
    # printable strings inside images
    s=$(strings "$img" | head -n 500 | tr '\n' ' ')
    while read -r kw; do
      [[ -z "$kw" ]] && continue
      grep -Eiq -- "$kw" <<<"$s" && printf '%s,image_strings,"%s"\n' "$img" "$kw" >> "$out"
    done < "$KEYWORDS_FILE"

    if command -v exiftool >/dev/null 2>&1; then
      gps=$(exiftool -s -s -s -GPSPosition "$img" 2>/dev/null | tr -d ' ')
      [[ -n "$gps" ]] && printf '%s,exif_gps,"%s"\n' "$img" "$gps" >> "$out"
      cam=$(exiftool -s -s -s -Model "$img" 2>/dev/null)
      [[ -n "$cam" ]] && printf '%s,exif_model,"%s"\n' "$img" "$cam" >> "$out"
    fi
  done < <(find "$root" -type f \( -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.webp' \) -print0)

  ok "Leak scan complete → $out"
}

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
  leak_scan "$@"
fi
