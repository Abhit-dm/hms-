#!/bin/bash
# Deploy abhitcare.cloud (HMS). Run by the GitHub webhook (/etc/webhook.conf) or by hand.
set -e
SITE=/var/www/abhitcare.cloud
APP=$SITE/app

# 1. Download the latest code
cd $APP
git pull origin main

# 2. Update backend and database schema (database: $SITE/data/hms.db, settings: $SITE/.env)
cd $APP/backend
npm install
npx prisma generate
npx prisma db push --accept-data-loss
pm2 restart hms-backend

# 3. Rebuild the frontend
cd $APP/frontend
npm install
npm run build

# 4. Restore web permissions on the code
chown -R www-data:www-data $APP
