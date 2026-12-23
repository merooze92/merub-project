#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
url="${1:-}"
url="${url%/}"
if [[ ! $url =~ ^https://[a-z0-9-]+\.onrender\.com$ ]]; then
  echo "Pass the HTTPS address of your own Render web service." >&2
  exit 2
fi
# Validate readiness and browser access without sending account credentials.
curl --max-time 120 -fsS "$url/health" | node -e '
let body="";
process.stdin.on("data",s=>body+=s).on("end",()=>{
  if(JSON.parse(body).ready!==true)process.exit(1);
});'
curl --max-time 30 -fsS -X OPTIONS -H "Origin: https://lifesync-bc39f.web.app" \
  -D - -o /dev/null "$url/lifesyncAssistant" | tr -d '\r' | grep -iFx "Access-Control-Allow-Origin: https://lifesync-bc39f.web.app"
flutter build web --release --dart-define="LIFESYNC_AI_URL=$url"
firebase deploy --only hosting --project lifesync-part1
