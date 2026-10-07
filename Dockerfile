# --- STAGE 1: BUILD ---
FROM node:22-alpine AS builder
WORKDIR /app

COPY package*.json ./
RUN npm install

COPY . .
ENV NODE_OPTIONS="--max-old-space-size=2048"
RUN npx nest build

# --- STAGE 2: RUNTIME ---
FROM node:22-alpine AS node-service
WORKDIR /app

COPY package*.json ./
RUN npm install --omit=dev

COPY --from=builder /app/dist ./dist
COPY --from=builder /app/artifacts ./artifacts

CMD ["node", "dist/src/main.js"]