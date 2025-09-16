#!/usr/bin/env bash
set -Eeuo pipefail
source "config/config.sh"
source "modules/utils.sh"

show_menu() {
cat <<'MENU'
======================================
   NetSentinel - Social OSINT Toolkit
======================================
[1] Profile Info Analyzer
[2] SockPuppet Detector
[3] Hashtag Spread Mapper
[4] Stealth Leak Scanner
[5] Generate Report
[9] Quick Demo (offline)
[0] Exit
======================================
MENU
}

quick_demo() {
  mkout
  # Prepare two offline example pages (toy text)
  cat > data/raw/demo1.html <<'HTML'
<html><body>
  <div>@alice_prime</div>
  <div>Works at ExampleCorp</div>
  <div>Contact: alice.prime@example.com</div>
  <div>Based in Bengaluru</div>
  <img src="pic1.jpg"/><img src="pic2.jpg"/>
</body></html>
HTML
  cat > data/raw/demo2.html <<'HTML'
<html><body>
  <div>@prime_alice</div>
  <div>Employer: Example Corp</div>
  <div>Email: a.prime+work@example.com</div>
  <div>From: Bangalore, India</div>
  <img src="pic3.jpg"/>
</body></html>
HTML

  bash modules/profile_analyzer.sh demo file://$PWD/data/raw/demo1.html --offline
  bash modules/profile_analyzer.sh demo file://$PWD/data/raw/demo2.html --offline
  bash modules/sockpuppet_detector.sh "$NS_DATA_PROCESSED" 50
  bash modules/hashtag_mapper.sh demo "#example" data/raw/demo1.html data/raw/demo2.html
  bash modules/leak_scanner.sh data/raw
  bash modules/report_generator.sh
}

main() {
  mkout
  require_cmd bash curl grep sed awk sort uniq cut head sha1sum
  [[ -f config/config.sh ]] || { err "Missing config/config.sh"; exit 1; }

  while true; do
    show_menu
    read -rp "Enter choice: " ch
    case "$ch" in
      1)
        read -rp "Platform label: " plat
        read -rp "Profile URL or offline file path: " tgt
        read -rp "Use offline file? (y/N): " off
        [[ "$off" =~ ^[Yy]$ ]] && extra="--offline" || extra=""
        bash modules/profile_analyzer.sh "$plat" "$tgt" "$extra"
        ;;
      2)
        read -rp "Processed CSV directory (default data/processed): " pdir
        pdir=${pdir:-data/processed}
        read -rp "Similarity threshold (0-100, default $SOCKPUPPET_SIM_THRESHOLD): " sth
        sth=${sth:-$SOCKPUPPET_SIM_THRESHOLD}
        bash modules/sockpuppet_detector.sh "$pdir" "$sth"
        ;;
      3)
        read -rp "Platform label: " plat
        read -rp "Keyword/Hashtag (e.g., #hack): " tag
        echo "Enter 1..N URLs or offline files (end with blank line):"
        sources=()
        while IFS= read -r line; do
          [[ -z "$line" ]] && break
          sources+=("$line")
        done
        bash modules/hashtag_mapper.sh "$plat" "$tag" "${sources[@]}"
        ;;
      4)
        read -rp "Directory to scan for leaks (default .): " dir
        dir=${dir:-.}
        bash modules/leak_scanner.sh "$dir"
        ;;
      5)
        bash modules/report_generator.sh
        ;;
      9)
        quick_demo
        ;;
      0) exit 0 ;;
      *) echo "Invalid choice" ;;
    esac
  done
}

main "$@"
