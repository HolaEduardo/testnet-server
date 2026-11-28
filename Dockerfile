# --- STAGE 1: BUILD ---
FROM node:22-slim AS builder
WORKDIR /app

COPY package*.json ./
RUN npm install

COPY . .
ENV NODE_OPTIONS="--max-old-space-size=2048"
RUN npx nest build

# --- STAGE 2: DEPENDENCIAS DE PRODUCCIÓN ---
FROM node:22-slim AS deps
WORKDIR /app
COPY package*.json ./
RUN npm install --omit=dev

# --- STAGE 3: RUNTIME (sin shell) ---
FROM gcr.io/distroless/nodejs22-debian12:nonroot AS node-service
WORKDIR /app

COPY --from=deps    /app/node_modules ./node_modules
COPY --from=builder /app/dist         ./dist
COPY package.json ./
COPY .env ./

# La imagen ya tiene "node" como entrypoint
CMD ["dist/src/main.js"]