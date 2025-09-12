#!/bin/bash

# ✅ Load NVM properly
export NVM_DIR="$HOME/.nvm"
[ -s "$NVM_DIR/nvm.sh" ] && source "$NVM_DIR/nvm.sh"

# ✅ Use Node.js version (adjust based on installed version)
nvm install 24.6.0 > /dev/null
nvm use 24.6.0

# ✅ Ensure required commands are available
command -v newman >/dev/null 2>&1 || { echo "❌ 'newman' not found. Aborting."; exit 1; }
command -v jq >/dev/null 2>&1 || { echo "❌ 'jq' not found. Aborting."; exit 1; }

# 📅 Date + Time for subject and report reference
TODAY=$(date +"%Y-%m-%d | %I:%M %p")
DATE_FOLDER=$(date +"%Y-%m-%d_%H-%M")

# ✅ Clone or pull latest Bitbucket repo
REPO_DIR="/tmp/instore-api-automation"
if [ -d "$REPO_DIR" ]; then
  echo "📢 Repo exists, pulling latest changes..."
  git -C "$REPO_DIR" pull
else
  echo "📢 Cloning repo fresh..."
  git clone https://ManaliMalkani@bitbucket.org/c4hybris/instore-api-automation.git "$REPO_DIR"
fi

# ✅ Use fresh collection from repo
COLLECTION_PATH="$REPO_DIR/postman/collections/EVS Collection Automation.postman_collection.json"
ENV_PATH="$REPO_DIR/EnvironmentVariable/PROD.postman_environment.json"
DATA_PATH="$REPO_DIR/postman/data/users.csv"
REPORT_FOLDER="/Users/manalimalkani/Library/CloudStorage/OneDrive-MAFRetail/API Test reports/Evs Daily Reports/$DATE_FOLDER"
SUMMARY_JSON="$REPORT_FOLDER/newman-summary.json"
REPORT_HTML="$REPORT_FOLDER/report.html"

SHAREPOINT_REPORT_LINK="https://mafcarrefour-my.sharepoint.com/my?id=%2Fpersonal%2Fmamalkani%5Fmafcarrefour%5Fcom%2FDocuments%2FAPI%20Test%20reports%2FEvs%20Daily%20Reports&FolderCTID=0x012000732A3CC68FC4B24C9D4ED4A3139A1A97"

mkdir -p "$REPORT_FOLDER"

# ♻️ Cleanup old reports older than 2 days
echo "♻️ Cleaning old reports..."
find "/Users/manalimalkani/Library/CloudStorage/OneDrive-MAFRetail/API Test reports/Evs Daily Reports" -type d -mtime +2 -exec rm -rf {} +

# ✅ Step 1: Run Newman with htmlextra + JSON (absolute path to newman)
$(which newman) run "$COLLECTION_PATH" -e "$ENV_PATH" -d "$DATA_PATH" \
  --reporters cli,json,htmlextra \
  --reporter-json-export "$SUMMARY_JSON" \
  --reporter-htmlextra-export "$REPORT_HTML"

# ✅ Step 2: Extract Summary Stats (using jq safely)
ITERATIONS=$($(which jq) '.run.stats.iterations.total' "$SUMMARY_JSON")
REQUESTS=$($(which jq) '.run.stats.requests.total' "$SUMMARY_JSON")
ASSERTIONS=$($(which jq) '.run.stats.assertions.total' "$SUMMARY_JSON")
FAILURES=$($(which jq) '.run.stats.assertions.failed' "$SUMMARY_JSON")
PASSED=$((ASSERTIONS - FAILURES))

# ✅ Step 3: Max/Min Response Time
MAX_TIME=$($(which jq) '[.run.executions[] | select(.response.responseTime != null) | .response.responseTime] | max' "$SUMMARY_JSON")
MIN_TIME=$($(which jq) '[.run.executions[] | select(.response.responseTime != null) | .response.responseTime] | min' "$SUMMARY_JSON")

# ✅ Step 4: Total Duration
START_TIME=$($(which jq) -r '.run.timings.started' "$SUMMARY_JSON")
END_TIME=$($(which jq) -r '.run.timings.completed' "$SUMMARY_JSON")

if [[ "$START_TIME" =~ ^[0-9]+$ && "$END_TIME" =~ ^[0-9]+$ ]]; then
  DURATION_MS=$((END_TIME - START_TIME))
  TOTAL_DURATION=$(awk "BEGIN {printf \"%.2f\", $DURATION_MS/1000}")
else
  TOTAL_DURATION="N/A"
fi

# ✅ Step 5: Email Body
EMAIL_BODY=$(cat <<EOF
Hi Team,

Please find below the API Test Summary of EVS ✅

📊 TEST SUMMARY
───────────────────────────────
🔁 Iterations         : $ITERATIONS
📡 Requests           : $REQUESTS
📝 Assertions         : $ASSERTIONS
✅ Passed             : $PASSED
❌ Failures           : $FAILURES

⏱️ RESPONSE TIMES
───────────────────────────────
🚀 Max Response       : ${MAX_TIME} ms
🐢 Min Response       : ${MIN_TIME} ms
🕒 Total Duration     : ${TOTAL_DURATION} seconds

📎 REPORT LINK
───────────────────────────────
🔗 $SHAREPOINT_REPORT_LINK

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
Thanks & Regards
EOF
)

# ✅ Step 6: Send Email via API
JSON_PAYLOAD=$($(which jq) -n \
  --arg subject "EVS | Daily API Summary | $TODAY" \
  --arg to "ssrivastav@mafcarrefour.com" \
  --arg from "mamalkani@mafcarrefour.com" \
  --arg cc "mamalkani@mafcarrefour.com" \
  --arg body "$EMAIL_BODY" \
  '{subject: $subject, toMailId: $to, fromMailId: $from, CC: $cc, body: $body}')

curl --fail --show-error --location 'https://erefundprod.retailsso.com/createrefundreport' \
  --header 'accept: application/json' \
  --header 'Content-Type: application/json' \
  --header 'channelId: intellPlanner' \
  --data-raw "$JSON_PAYLOAD"

STATUS=$?
if [ $STATUS -eq 0 ]; then
  echo "✅ Report email sent successfully at $TODAY ✅"
else
  echo "❌ Failed to send report email ❌"
fi
