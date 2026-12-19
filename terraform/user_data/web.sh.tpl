#!/bin/bash
set -euxo pipefail
dnf install -y nginx

cat > /etc/nginx/nginx.conf <<'CONF'
user nginx;
worker_processes auto;
error_log /var/log/nginx/error.log;
pid /run/nginx.pid;

events { worker_connections 1024; }

http {
  access_log /var/log/nginx/access.log;

  server {
    listen ${web_port} default_server;

    # Re-resolve the internal ALB name regularly (its IPs can change)
    resolver 169.254.169.253 valid=30s;
    set $upstream http://${app_alb_dns};

    add_header X-Served-By $hostname always;

    location = /health {
      access_log off;
      default_type text/plain;
      return 200 "ok\n";
    }

    location / {
      proxy_pass $upstream;
      proxy_set_header Host $host;
    }
  }
}
CONF

systemctl enable --now nginx
