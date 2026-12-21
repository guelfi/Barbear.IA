# Build stage — cross-compile from host arch to linux/arm64
FROM --platform=$BUILDPLATFORM node:22-alpine AS builder

WORKDIR /app

# Instalar versão estável do npm para consistência
RUN npm install -g npm@10

# Copy package files
COPY package*.json ./

# Instalar dependências - forçar npm install para evitar bug do rollup
RUN echo "📦 Removendo package-lock.json e usando npm install limpo" && \
    rm -f package-lock.json && \
    npm install --no-audit --no-fund

# Copy source code
COPY . .

ARG VITE_BASE_PATH=/
ENV VITE_BASE_PATH=$VITE_BASE_PATH
ARG VITE_API_URL=https://barbear.me/api/v1
ENV VITE_API_URL=$VITE_API_URL

# Build the application with debug info
RUN echo "🏗️ Iniciando build de produção..." && \
    npm run build && \
    echo "✅ Build concluído. Verificando arquivos gerados:" && \
    ls -la build/ && \
    echo "📄 Conteúdo do index.html:" && \
    head -20 build/index.html

# Production stage — pinned slim alpine nginx for ARM64 + CVE baseline
FROM nginx:1.30.8-alpine3.24-slim@sha256:e9eaa7298465eab06d618c51556fdcf3fb5061f9ff40bd28ee898fbd7ee7f900 AS final

# Preserve nginx configs across apk upgrade (security patches without wiping /etc/nginx)
# Mude APK_REFRESH para forçar novo apk upgrade quando o cache de build segurar pacotes vulneráveis
ARG APK_REFRESH=2026-12-21
RUN echo "apk refresh: ${APK_REFRESH}" \
    && cp -a /etc/nginx /tmp/nginx-orig \
    && apk upgrade --no-cache \
    && rm -rf /etc/nginx \
    && mv /tmp/nginx-orig /etc/nginx \
    && mkdir -p /run/nginx

# Copy built application (Vite builds to 'build' directory)
COPY --from=builder /app/build /usr/share/nginx/html

# Copy nginx configuration
COPY nginx.conf /etc/nginx/conf.d/default.conf

# Expose port 80
EXPOSE 80

# Health check para monitoramento automático
HEALTHCHECK --interval=30s --timeout=3s --start-period=10s --retries=3 \
  CMD wget -q -O /dev/null http://127.0.0.1/health || exit 1

# Start nginx
CMD ["nginx", "-g", "daemon off;"]
