#!/bin/zsh
set -euo pipefail

# Move to the Jenkins workspace directory where stock.sh and stockQuote.py live
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$SCRIPT_DIR"

# Create a local virtual environment inside the workspace if missing
if [ ! -d ".venv" ]; then
  python3 -m venv .venv
fi

# Install or update dependencies inside .venv
.venv/bin/python -m pip install --upgrade pip -q
if [ -f "requirements.txt" ]; then
  .venv/bin/pip install -r requirements.txt -q
else
  .venv/bin/pip install yfinance pandas numpy plotly requests pymysql -q
fi

# Ensure expected working subdirectories exist
mkdir -p stockHTML stockfiles

echo "Running $SCRIPT_DIR/stockQuote.py..."
.venv/bin/python stockQuote.py

# Upload generated HTML reports to fastsnowboarder.com with retry loop
REMOTE_DEST="fastsnow@fastsnowboarder.com:~/public_html/stock_report/"
MAX_RETRIES=3
RETRY_DELAY=5

if ls stockHTML/*.html 1> /dev/null 2>&1; then
  for ((i=1; i<=MAX_RETRIES; i++)); do
    echo "Uploading HTML reports to $REMOTE_DEST (Attempt $i/$MAX_RETRIES)..."
    if rsync -avz --timeout=30 stockHTML/*.html "$REMOTE_DEST"; then
      echo "Upload succeeded."
      break
    fi

    if [ "$i" -eq "$MAX_RETRIES" ]; then
      echo "ERROR: Upload failed after $MAX_RETRIES attempts."
      exit 1
    fi

    echo "Upload failed; retrying in ${RETRY_DELAY}s..."
    sleep "$RETRY_DELAY"
  done
else
  echo "WARNING: No .html files found in stockHTML/ to upload."
fi
