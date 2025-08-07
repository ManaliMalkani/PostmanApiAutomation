#!/bin/bash

# Load NVM
export NVM_DIR="$HOME/.nvm"
source "$NVM_DIR/nvm.sh"

# Use Node.js v24.5.0
nvm install 24.5.0 > /dev/null
nvm use 24.5.0

# 📅 Date + Time
TODAY=$(date +"%Y-%m-%d | %I:%M %p")
DATE_FOLDER=$(date +"%Y-%m-%d_%H-%M")
REPORTS_DIR="$HOME/Library/CloudStorage/OneDrive-MAFRetail/API Test reports/Evs Daily Reports/$DATE_FOLDER"

# 📁 Create folder for reports
mkdir -p "$REPORTS_DIR"

# 📦 Repo setup
REPO_DIR="$HOME/instore-api-automation"
COLLECTION_PATH="$REPO_DIR/postman/collections/EVS Collection Automation.postman_collection.json"
ENV_PATH="$REPO_DIR/postman/environments/evs-qa.postman_environment.json"
HTML_REPORT_PATH="$REPORTS_DIR/report.html"
JSON_REPORT_PATH="$REPORTS_DIR/newman-summary.json"

echo "📢 Repo exists, pulling latest changes..."
git -C "$REPO_DIR" pull

echo "♻️ Cleaning old reports..."
rm -f "$REPORTS_DIR"/*.json "$REPORTS_DIR"/*.html

# ▶️ Run Newman Test
echo "🚀 Running Newman collection..."
npx newman run "$COLLECTION_PATH" \
    -e "$ENV_PATH" \
    --reporters cli,html,json \
    --reporter-html-export "$HTML_REPORT_PATH" \
    --reporter-json-export "$JSON_REPORT_PATH"

# ✅ Validate output
if [ ! -f "$JSON_REPORT_PATH" ]; then
  echo "❌ Newman run failed or no JSON report found."
  exit 1
fi

# 📊 Extract summary stats
TOTAL_REQUESTS=$(jq '.run.stats.requests.total' "$JSON_REPORT_PATH")
TOTAL_FAILURES=$(jq '.run.stats.tests.failed' "$JSON_REPORT_PATH")
TOTAL_TESTS=$(jq '.run.stats.tests.total' "$JSON_REPORT_PATH")
TOTAL_ASSERTIONS_FAILED=$(jq '.run.failures | length' "$JSON_REPORT_PATH")

# 📨 Email body
EMAIL_BODY=$(cat <<EOF
<h2>📋 EVS API Automation Report</h2>
<p><strong>Date:</strong> $TODAY</p>
<p><strong>Total Requests:</strong> $TOTAL_REQUESTS</p>
<p><strong>Total Tests:</strong> $TOTAL_TESTS</p>
<p><strong>Test Failures:</strong> $TOTAL_FAILURES</p>
<p><strong>Assertion Failures:</strong> $TOTAL_ASSERTIONS_FAILED</p>
<p>🔗 <a href="$HTML_REPORT_PATH">View HTML Report</a></p>
EOF
)

# 📧 Send Report (Dummy API)
curl --location 'https://api-test.retailsso.com/v1/evs/send-automation-report' \
--header 'Content-Type: application/json' \
--data "{
    \"subject\": \"EVS Automation Report - $TODAY\",
    \"body\": \"$EMAIL_BODY\"
}"

echo "✅ Report email sent successfully at $TODAY ✅"