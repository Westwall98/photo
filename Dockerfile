# Based on the Dockerfiles posted by dbolger and LostXine in
# sambecker/exif-photo-blog issue #132, updated for the current codebase:
#   - node:18-alpine -> node:22-alpine (Next 16 requires Node >= 20.9)
#   - pnpm is installed explicitly, matching packageManager pnpm@12.30.1
#   - output: 'standalone' (added in next.config.ts), from dbolger's case

FROM node:22-alpine AS deps
WORKDIR /app
RUN apk add --no-cache libc6-compat
RUN npm install -g pnpm@12.30.1 --no-audit --no-fund
COPY package.json pnpm-lock.yaml pnpm-workspace.yaml ./
RUN pnpm install --frozen-lockfile

# Next 16.5.3 hard-codes a 7s timeout when fetching upstream images
# (node_modules/next/dist/server/image-optimizer.js: timeout: 7000).
# Large R2 originals via Cloudflare can take longer (observed 504 /
# "upstream image response timed out"). Raise it to 30s. If Next is updated,
# verify this sed still matches (grep "timeout: 7000" in that file).
RUN sed -i 's/timeout: 7000/timeout: 30000/' \
    node_modules/next/dist/server/image-optimizer.js \
    node_modules/next/dist/esm/server/image-optimizer.js

FROM node:22-alpine AS builder
WORKDIR /app
RUN apk add --no-cache libc6-compat
RUN npm install -g pnpm@12.30.1 --no-audit --no-fund
COPY --from=deps /app/node_modules ./node_modules
COPY . .

# NEXT_PUBLIC_* values are inlined into the client bundle by `next build`,
# so they must be present at BUILD time (runtime env alone is not enough).
ARG NEXT_PUBLIC_DOMAIN
ARG NEXT_PUBLIC_CLOUDFLARE_R2_BUCKET
ARG NEXT_PUBLIC_CLOUDFLARE_R2_ACCOUNT_ID
ARG NEXT_PUBLIC_CLOUDFLARE_R2_PUBLIC_DOMAIN
ARG NEXT_PUBLIC_NAV_TITLE=
ARG NEXT_PUBLIC_META_TITLE=
ARG NEXT_PUBLIC_IMAGE_QUALITY=
ARG NEXT_PUBLIC_LOCALE=
ARG NEXT_PUBLIC_PRESERVE_ORIGINAL_UPLOADS=
ARG NEXT_PUBLIC_SOCIAL_NETWORKS=
ARG NEXT_PUBLIC_DISABLE_BLUR=
ARG NEXT_PUBLIC_HIDE_TEMPLATE_ATTRIBUTION=
# Only used during `next build` (Auth.js otherwise logs MissingSecret while
# prerendering). It is NOT copied into the runner stage; runtime auth reads
# the real value from `.env` via env_file.
ARG AUTH_SECRET
ENV NEXT_PUBLIC_DOMAIN=$NEXT_PUBLIC_DOMAIN \
    NEXT_PUBLIC_CLOUDFLARE_R2_BUCKET=$NEXT_PUBLIC_CLOUDFLARE_R2_BUCKET \
    NEXT_PUBLIC_CLOUDFLARE_R2_ACCOUNT_ID=$NEXT_PUBLIC_CLOUDFLARE_R2_ACCOUNT_ID \
    NEXT_PUBLIC_CLOUDFLARE_R2_PUBLIC_DOMAIN=$NEXT_PUBLIC_CLOUDFLARE_R2_PUBLIC_DOMAIN \
    NEXT_PUBLIC_NAV_TITLE=$NEXT_PUBLIC_NAV_TITLE \
    NEXT_PUBLIC_META_TITLE=$NEXT_PUBLIC_META_TITLE \
    NEXT_PUBLIC_IMAGE_QUALITY=$NEXT_PUBLIC_IMAGE_QUALITY \
    NEXT_PUBLIC_LOCALE=$NEXT_PUBLIC_LOCALE \
    NEXT_PUBLIC_PRESERVE_ORIGINAL_UPLOADS=$NEXT_PUBLIC_PRESERVE_ORIGINAL_UPLOADS \
    NEXT_PUBLIC_SOCIAL_NETWORKS=$NEXT_PUBLIC_SOCIAL_NETWORKS \
    NEXT_PUBLIC_DISABLE_BLUR=$NEXT_PUBLIC_DISABLE_BLUR \
    NEXT_PUBLIC_HIDE_TEMPLATE_ATTRIBUTION=$NEXT_PUBLIC_HIDE_TEMPLATE_ATTRIBUTION \
    AUTH_SECRET=$AUTH_SECRET \
    NEXT_TELEMETRY_DISABLED=1

# Note: no database is contacted here. `next build` catches unavailable-DB
# errors and prerenders the empty state; pages are revalidated after uploads.
RUN pnpm build

FROM node:22-alpine AS runner
WORKDIR /app
ENV NODE_ENV=production \
    NEXT_TELEMETRY_DISABLED=1 \
    HOSTNAME=0.0.0.0 \
    PORT=3000
RUN apk add --no-cache libc6-compat

# server.js and its minimal node_modules come from .next/standalone;
# static assets and public files must be copied alongside it.
COPY --from=builder /app/.next/standalone ./
COPY --from=builder /app/.next/static ./.next/static
COPY --from=builder /app/public ./public

EXPOSE 3000
CMD ["node", "server.js"]
