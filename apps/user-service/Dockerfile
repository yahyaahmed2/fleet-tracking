FROM node:24-alpine

WORKDIR /app

COPY package.json package-lock.json ./
COPY apps/user-service/package.json ./apps/user-service/package.json
COPY packages/shared/package.json ./packages/shared/package.json

RUN npm ci

COPY apps/user-service ./apps/user-service
COPY packages/shared ./packages/shared

CMD ["npm", "run", "start", "--workspace=@fleet/user-service"]
