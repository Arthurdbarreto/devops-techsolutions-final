# TechSolutions — imagem da aplicação web (Nginx)
# Build: docker build -t docker.io/arthurdbarreto/techsolutions:2.0.0 .
FROM nginx:1.27-alpine

LABEL org.opencontainers.image.title="techsolutions"
LABEL org.opencontainers.image.description="Aplicacao web estatica TechSolutions - Pratica Integradora Final de DevOps"

# Copia apenas a pagina estatica. Nao copiar .env, secrets/ ou backups/.
COPY app/ /usr/share/nginx/html/

EXPOSE 80

HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
  CMD wget -q -O /dev/null http://127.0.0.1/ || exit 1
