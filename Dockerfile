# Image de production : `next start` derrière un reverse proxy (voir compose.prod.yml).

FROM node:24-bookworm-slim AS base
# OpenSSL : requis par le moteur de migrations de Prisma.
RUN apt-get update \
  && apt-get install -y --no-install-recommends openssl ca-certificates \
  && rm -rf /var/lib/apt/lists/*
ENV NEXT_TELEMETRY_DISABLED=1
WORKDIR /app

FROM base AS build
# Le `postinstall` lance `prisma generate` : il lui faut le schéma et sa configuration.
COPY package.json package-lock.json prisma7.config.ts ./
COPY prisma prisma
RUN npm ci
COPY . .
# Le `.env` de production n'est monté que le temps du build : les variables
# NEXT_PUBLIC_* sont inscrites dans le code du navigateur, et les pages statiques
# doivent savoir si une base est configurée. Il ne reste pas dans l'image.
RUN --mount=type=secret,id=env,target=/app/.env npm run build

FROM base
ENV NODE_ENV=production
# `node` doit pouvoir écrire dans `.next` (cache des pages).
COPY --from=build --chown=node:node /app ./
USER node
EXPOSE 3000
# Applique les migrations en attente, puis démarre le site.
CMD ["sh", "-c", "npx prisma migrate deploy && exec npx next start -H 0.0.0.0 -p 3000"]
