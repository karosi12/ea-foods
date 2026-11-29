# syntax=docker/dockerfile:1

# ---- deps: production dependencies only -----------------------------------------------
FROM node:22-alpine AS deps
WORKDIR /app
COPY package.json package-lock.json ./
RUN npm ci --omit=dev --ignore-scripts && npm cache clean --force

# ---- runtime: distroless Node, no shell or package manager, runs as non-root ----------
FROM gcr.io/distroless/nodejs22-debian13:nonroot AS runtime
WORKDIR /app

ENV NODE_ENV=production \
    PORT=3000

COPY --from=deps /app/node_modules ./node_modules
COPY package.json ./
COPY src ./src

USER nonroot
EXPOSE 3000

# The image's entrypoint is node.
CMD ["src/server.js"]
