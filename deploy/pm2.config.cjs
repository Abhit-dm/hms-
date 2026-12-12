// PM2 process for abhitcare.cloud (HMS backend). Start with: pm2 start /var/www/abhitcare.cloud/server/pm2.config.cjs
module.exports = {
  apps: [
    {
      name: "hms-backend",
      cwd: "/var/www/abhitcare.cloud/app/backend",
      script: "src/server.js",
    },
  ],
};
