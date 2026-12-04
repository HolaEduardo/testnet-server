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

# --- STAGE 3: RUNTIME ---
FROM node:22-slim AS node-service
WORKDIR /app

COPY --from=deps /app/node_modules ./node_modules
COPY --from=builder /app/dist ./dist
COPY package.json ./
COPY .env ./

CMD ["node", "dist/src/main.js"]