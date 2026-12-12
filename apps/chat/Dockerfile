FROM node:24-alpine

WORKDIR /app

COPY package.json package-lock.json ./
COPY apps/chat/package.json ./apps/chat/package.json
COPY apps/simulator/package.json ./apps/simulator/package.json
COPY apps/tracker-service/package.json ./apps/tracker-service/package.json
COPY packages/shared/package.json ./packages/shared/package.json

RUN npm ci

COPY apps/chat ./apps/chat
COPY apps/tracker-service/src/services/auth-token.service.js ./apps/tracker-service/src/services/auth-token.service.js

CMD ["npm", "run", "start", "--workspace=@fleet/chat"]
