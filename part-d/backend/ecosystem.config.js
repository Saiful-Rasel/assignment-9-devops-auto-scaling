
module.exports = {
  apps: [
    {
      name: "bmi-backend",
      script: "src/server.js",
      cwd: "/opt/bmi-backend/current",

      // One process per EC2; the ASG handles horizontal scaling.
      instances: 1,
      exec_mode: "fork",

      autorestart: true,
      watch: false,
      max_memory_restart: "300M",

      env_production: {
        NODE_ENV: "production",
        PORT: 3000,
      },

      // Keep logs outside the deployment directory.
      out_file: "/var/log/bmi-backend/out.log",
      error_file: "/var/log/bmi-backend/error.log",
      merge_logs: true,
      time: true,
    },
  ],
};
