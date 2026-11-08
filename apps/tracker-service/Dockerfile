FROM node:24-alpine

WORKDIR /app

COPY package.json package-lock.json ./
COPY apps/simulator/package.json ./apps/simulator/package.json
COPY apps/tracker-service/package.json ./apps/tracker-service/package.json
COPY packages/shared/package.json ./packages/shared/package.json

RUN npm ci

COPY apps/tracker-service ./apps/tracker-service
COPY packages/shared ./packages/shared

CMD ["npm", "run", "start", "--workspace=@fleet/tracker-service"]
