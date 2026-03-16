FROM nginx:alpine

LABEL maintainer="LokiGuard"
LABEL description="Nginx reverse proxy with TLS camouflage for V2Ray"

RUN apk add --no-cache gettext

COPY nginx.conf.template /etc/nginx/nginx.conf.template
COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

COPY certs/cert.pem /etc/nginx/certs/cert.pem
COPY certs/key.pem /etc/nginx/certs/key.pem

COPY camouflage/ /usr/share/nginx/html/

EXPOSE 443/tcp 80/tcp

ENTRYPOINT ["/entrypoint.sh"]
