#!/usr/bin/env bash
# NetSentinel config

# User agent for polite fetching
NS_USER_AGENT="NetSentinel/1.0 (+local; bash-only)"
NS_TIMEOUT=20
NS_RETRY=2
NS_SLEEP=1

# Output directories
NS_DATA_RAW="data/raw"
NS_DATA_PROCESSED="data/processed"
NS_REPORTS="reports"
NS_LOGS="logs"

# Risk weights (tweakable)
WEIGHT_EMAIL=25
WEIGHT_PHONE=25
WEIGHT_LOCATION=15
WEIGHT_EMPLOYER=10
WEIGHT_LINKED_HANDLES=15
WEIGHT_EXIF_GPS=20
WEIGHT_PUBLIC_PHOTOS=10

# Sockpuppet similarity threshold (0–100)
SOCKPUPPET_SIM_THRESHOLD=65

# Optional: turn on jq if present
USE_JQ=1

# Keywords for leak scanner
KEYWORDS_FILE="config/keywords.txt"

# Default platform scrapers (html scraping demo-friendly)
# For real use, point to endpoints or saved files
