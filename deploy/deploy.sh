#!/usr/bin/env bash
# Deploy abhitcare.cloud (HMS) from GitHub main. Run by the GitHub workflow (.github/workflows/deploy.yml), whose
# SSH key can run nothing but this script (see /root/.ssh/authorized_keys), or by hand.
#
# Backs up the database, updates the code, updates the database schema WITHOUT dropping data (a change that
# would lose data stops the deploy), builds the frontend next to the live one and swaps it in, restarts the
# backend (it runs as user hms), and goes back to the previous code if anything fails.
set -Eeuo pipefail
SITE=/var/www/abhitcare.cloud
APP=$SITE/app
U=hms
NAME=hms-backend
export PATH=$PATH:/usr/local/bin:/usr/bin
exec > >(tee -a /var/log/hms-deploy.log) 2>&1

exec 9>/var/lock/hms-deploy.lock
flock -w 900 9 || { echo "another deploy is still running"; exit 1; }

cd "$APP"
PREV=$(git rev-parse HEAD)
git fetch -q origin main
NEXT=$(git rev-parse origin/main)
echo "$(date -Is) deploy: ${PREV:0:7} -> ${NEXT:0:7}"
if [ "$PREV" = "$NEXT" ] && [ -z "$(git status --porcelain --untracked-files=no)" ]; then
  echo "already up to date, nothing to deploy"; exit 0
fi

# Only docs or deploy files changed: update the checkout, nothing to rebuild or restart.
CHANGED=$(git diff --name-only "$PREV" "$NEXT" | grep -vE '^(deploy/|\.github/)|\.md$' || true)
if [ "$PREV" != "$NEXT" ] && [ -z "$CHANGED" ]; then
  git reset -q --hard "$NEXT" && chown -R "$U:$U" "$APP"
  echo "$(date -Is) only docs/deploy files changed, updated to $(git log -1 --format='%h %s') without a restart"
  exit 0
fi

# 1. Back up the database (pre-deploy copies are kept 14 days)
OUT=$SITE/backups/pre-deploy-$(date +%Y%m%d-%H%M%S)-${NEXT:0:7}.db
( umask 077
  python3 - "$SITE/data/hms.db" "$OUT" <<'PY'
import sqlite3, sys
s = sqlite3.connect(sys.argv[1]); d = sqlite3.connect(sys.argv[2]); s.backup(d); d.close(); s.close()
PY
  gzip "$OUT" )
find "$SITE/backups" -name 'pre-deploy-*.db.gz' -mtime +14 -delete
echo "database backed up to $OUT.gz"

SWAPPED=0
rollback() {
  trap - ERR
  echo "$(date -Is) DEPLOY FAILED, going back to ${PREV:0:7} (database backup: $OUT.gz)"
  cd "$APP"
  git reset -q --hard "$PREV"
  (cd backend && npm install --no-audit --no-fund && npx prisma generate) || true
  if [ "$SWAPPED" = 1 ] && [ -d frontend/dist.prev ]; then rm -rf frontend/dist && mv frontend/dist.prev frontend/dist; fi
  rm -rf frontend/dist.new
  chown -R "$U:$U" "$APP" "$SITE/data"
  pm2 restart "$NAME" >/dev/null || true
  sleep 3
  curl -fsS -m 5 http://127.0.0.1:5000/ready >/dev/null && echo "previous code is running again" || echo "WARNING: API still not answering"
  exit 1
}
trap rollback ERR

# 2. Update the code, backend packages and database schema
git reset -q --hard "$NEXT"
cd "$APP/backend"
npm install --no-audit --no-fund
npx prisma generate
npx prisma db push --skip-generate

# 3. Build the frontend next to the live one, then swap it in
cd "$APP/frontend"
npm install --no-audit --no-fund
rm -rf dist.new
npx vite build --outDir dist.new --emptyOutDir
test -f dist.new/index.html
rm -rf dist.prev
mv dist dist.prev && mv dist.new dist && SWAPPED=1

# 4. Restart and check
chown -R "$U:$U" "$APP" "$SITE/data"
pm2 restart "$NAME" >/dev/null
for _ in $(seq 1 20); do curl -fs -m 5 http://127.0.0.1:5000/ready >/dev/null 2>&1 && break; sleep 1; done
curl -fsS -m 5 http://127.0.0.1:5000/ready >/dev/null || rollback
trap - ERR
echo "$(date -Is) deployed $(git -C "$APP" log -1 --format='%h %s')"
