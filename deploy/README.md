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
| nginx.conf | Linked into /etc/nginx/sites-enabled/. Serves app/frontend/dist for abhitcare.cloud and www over HTTPS (certbot), sends /api/ to the backend on port 5000. /hooks/ returns 404: the webhook is turned off. |
| pm2.config.cjs | PM2 process `hms-backend`: app/backend, src/server.js, run as the system user `hms`, which owns app/, data/ and .env. |
| deploy.sh | Backs up the database, moves app/ to `origin/main`, installs packages, runs `prisma db push` (without `--accept-data-loss`, so a change that would drop data stops the deploy), builds the frontend next to the live one and swaps it in, restarts the backend, and goes back to the previous code if `/ready` does not answer. Log: /var/log/hms-deploy.log. |
| backup.sh | Run nightly at 02:30 UTC by /etc/cron.d/site-backups. |

## Deploying

`.github/workflows/deploy.yml` runs on every push to main. It connects over SSH with the repo secrets
`VPS_HOST`, `VPS_USERNAME` (root) and `VPS_SSH_KEY`. The server only lets that key run `server/deploy.sh`
(a `command=` entry in /root/.ssh/authorized_keys, comment `hms-github-deploy`). The old webhook
(/etc/webhook.conf) is turned off: it had no secret, so anyone could start a deploy.

To deploy by hand on the server: `/var/www/abhitcare.cloud/server/deploy.sh`

A schema change that removes columns or tables stops the deploy. Make such a change by hand after a backup.

Start or restore the backend: `pm2 start /var/www/abhitcare.cloud/server/pm2.config.cjs && pm2 save`

## Moving to another server

1. Stop the backend (`pm2 stop hms-backend`) and copy the whole `/var/www/abhitcare.cloud` folder.
2. Create the `hms` user (`useradd --system --user-group --no-create-home --shell /usr/sbin/nologin hms`)
   and give it app/, data/ and .env.
3. Link `server/nginx.conf` into `/etc/nginx/sites-enabled/`, issue certificates with certbot, and start
   PM2 from `server/pm2.config.cjs`.
4. Copy the `hms-github-deploy` line from /root/.ssh/authorized_keys, point the DNS records at the new
   server and update the `VPS_HOST` secret.
