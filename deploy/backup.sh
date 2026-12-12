#!/usr/bin/env bash
# Nightly backup of this site's SQLite database into backups/, keeping 14 days.
# Run by /etc/cron.d/site-backups. Restore: stop the app, gunzip the file over /var/www/abhitcare.cloud/data/hms.db, start the app.
set -euo pipefail
umask 077
SITE=/var/www/abhitcare.cloud
DB=/var/www/abhitcare.cloud/data/hms.db
OUT=$SITE/backups/hms-$(date +%F).db
python3 - "$DB" "$OUT" <<'PY'
import sqlite3, sys
src = sqlite3.connect(sys.argv[1])
dst = sqlite3.connect(sys.argv[2])
src.backup(dst)
dst.close()
src.close()
PY
gzip -f "$OUT"
find "$SITE/backups" -name 'hms-*.db.gz' -mtime +14 -delete
echo "$(date -Is) $DB -> $OUT.gz ($(du -h "$OUT.gz" | cut -f1))"
