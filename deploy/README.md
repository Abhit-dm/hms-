# abhitcare.cloud on the VPS

The files in this folder are copies of `/var/www/abhitcare.cloud/server/` on the VPS. The server copies are
the ones in use: when you change one, change it in both places.

```
/var/www/abhitcare.cloud/
  app/       this repo (branch main)
  data/      hms.db (SQLite). Not in git.
  .env       settings, including DATABASE_URL="file:/var/www/abhitcare.cloud/data/hms.db".
             app/backend/.env is a link to it.
  server/    nginx.conf, pm2.config.cjs, deploy.sh, backup.sh (copied here)
  backups/   nightly hms-YYYY-MM-DD.db.gz, kept 14 days
```

| File | What it does on the server |
|---|---|
| nginx.conf | Linked into /etc/nginx/sites-enabled/. Serves app/frontend/dist for abhitcare.cloud and www over HTTPS (certbot), sends /api/ to the backend on port 5000 and /hooks/ to the webhook service on port 9000. |
| pm2.config.cjs | PM2 process `hms-backend`: app/backend, src/server.js. |
| deploy.sh | Pulls main, installs packages, runs `prisma generate` and `prisma db push --accept-data-loss`, restarts the backend and rebuilds the frontend. Run by the `github-deploy` hook in /etc/webhook.conf (https://abhitcare.cloud/hooks/github-deploy) or by hand. |
| backup.sh | Run nightly at 02:30 UTC by /etc/cron.d/site-backups. |

Before deploying a schema change, back up `data/hms.db`: `prisma db push --accept-data-loss` drops columns
and tables that are no longer in the schema, together with their data. The hook has no secret, so anyone
who knows its address can start a deploy.

Start or restore the backend: `pm2 start /var/www/abhitcare.cloud/server/pm2.config.cjs && pm2 save`

## Moving to another server

1. Stop the backend (`pm2 stop hms-backend`) and copy the whole `/var/www/abhitcare.cloud` folder.
2. Install `webhook` and copy /etc/webhook.conf for the auto-deploy.
3. Link `server/nginx.conf` into `/etc/nginx/sites-enabled/`, issue certificates with certbot, and start
   PM2 from `server/pm2.config.cjs`.
4. Point the DNS records at the new server.
