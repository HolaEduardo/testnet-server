# --- STAGE 1: BUILD ---
FROM node:20-alpine AS builder
WORKDIR /app

COPY package*.json ./
RUN npm ci

COPY . .
RUN npx nest build

# --- STAGE 2: RUNTIME ---
FROM node:20-alpine AS node-service
WORKDIR /app

COPY package*.json ./
RUN npm ci --omit=dev

COPY --from=builder /app/dist ./dist

CMD ["node", "dist/src/main.js"]