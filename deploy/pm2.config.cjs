// PM2 process for abhitcare.cloud (HMS backend). Start with: pm2 start /var/www/abhitcare.cloud/server/pm2.config.cjs
// Runs as the system user "hms" (no login shell), which owns app/, data/ and .env. PM2 itself runs as root.
module.exports = {
  apps: [
    {
      name: "hms-backend",
      cwd: "/var/www/abhitcare.cloud/app/backend",
      script: "src/server.js",
      uid: "hms",
      gid: "hms",
      env: { HOME: "/var/www/abhitcare.cloud", USER: "hms" },
    },
  ],
};
