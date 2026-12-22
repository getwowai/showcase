# Image for the getwow.ai site, served from Azure (AKS) instead of Render.
#
# Render builds from source (`pnpm install; pnpm run build`) and serves with
# `next start`. It keeps doing exactly that until Render is closed: the
# standalone output below is switched on only here (STANDALONE=1), never in
# Render's build. Plan: getwowai/devops docs/guide/render-to-azure.md, step 3.
#
# Built by .github/workflows/build-azure.yml (manual) and deployed by
# getwowai/devops azure/sites, which pins the image tag.

FROM node:22.22.3-alpine@sha256:e58326d0d441090181ac150dc2078d3e2cf6a0d42e809aebba3ef5880935ffdd AS deps
RUN corepack enable && corepack prepare pnpm@10.6.1 --activate
WORKDIR /app
COPY package.json pnpm-lock.yaml ./
# --ignore-scripts: the only lifecycle script is `prepare: husky` (git hooks).
RUN pnpm install --frozen-lockfile --ignore-scripts

FROM node:22.22.3-alpine@sha256:e58326d0d441090181ac150dc2078d3e2cf6a0d42e809aebba3ef5880935ffdd AS builder
RUN corepack enable && corepack prepare pnpm@10.6.1 --activate
WORKDIR /app
COPY --from=deps /app/node_modules ./node_modules
COPY . .

# Build-time values. All are browser-public: NEXT_PUBLIC_* is inlined into the
# bundle by `next build`. Never pass a secret here. CLERK_SECRET_KEY is not
# needed: the site uses Clerk only in the browser (no clerkMiddleware, no
# server-side Clerk calls).
ARG NEXT_PUBLIC_SITE_URL=https://www.getwow.ai
ARG NEXT_PUBLIC_CLERK_PUBLISHABLE_KEY
ARG NEXT_PUBLIC_SENTRY_DSN
ARG NEXT_PUBLIC_MIXPANEL_TOKEN
ARG NEXT_PUBLIC_GA_ID
ARG NEXT_PUBLIC_WOW_APP_URL
ARG NEXT_PUBLIC_DEFAULT_LANDING_VARIANT
ARG NEXT_PUBLIC_FORCE_VARIANT_OVERRIDE
ARG NEXT_PUBLIC_WEBINAR_DATETIME
ENV NEXT_PUBLIC_SITE_URL=${NEXT_PUBLIC_SITE_URL} \
    NEXT_PUBLIC_CLERK_PUBLISHABLE_KEY=${NEXT_PUBLIC_CLERK_PUBLISHABLE_KEY} \
    NEXT_PUBLIC_SENTRY_DSN=${NEXT_PUBLIC_SENTRY_DSN} \
    NEXT_PUBLIC_MIXPANEL_TOKEN=${NEXT_PUBLIC_MIXPANEL_TOKEN} \
    NEXT_PUBLIC_GA_ID=${NEXT_PUBLIC_GA_ID} \
    NEXT_PUBLIC_WOW_APP_URL=${NEXT_PUBLIC_WOW_APP_URL} \
    NEXT_PUBLIC_DEFAULT_LANDING_VARIANT=${NEXT_PUBLIC_DEFAULT_LANDING_VARIANT} \
    NEXT_PUBLIC_FORCE_VARIANT_OVERRIDE=${NEXT_PUBLIC_FORCE_VARIANT_OVERRIDE} \
    NEXT_PUBLIC_WEBINAR_DATETIME=${NEXT_PUBLIC_WEBINAR_DATETIME}

ENV NODE_ENV=production NEXT_TELEMETRY_DISABLED=1 STANDALONE=1
RUN pnpm run build

FROM node:22.22.3-alpine@sha256:e58326d0d441090181ac150dc2078d3e2cf6a0d42e809aebba3ef5880935ffdd AS runner
RUN addgroup --system --gid 1001 nodejs && adduser --system --uid 1001 nextjs
WORKDIR /app
ENV NODE_ENV=production NEXT_TELEMETRY_DISABLED=1 PORT=3000 HOSTNAME=0.0.0.0
COPY --from=builder --chown=nextjs:nodejs /app/.next/standalone ./
COPY --from=builder --chown=nextjs:nodejs /app/.next/static ./.next/static
COPY --from=builder --chown=nextjs:nodejs /app/public ./public
USER nextjs
EXPOSE 3000
CMD ["node", "server.js"]
