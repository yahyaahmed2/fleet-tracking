FROM node:24-alpine

WORKDIR /app

COPY package.json package-lock.json ./
COPY apps/chat/package.json ./apps/chat/package.json
COPY apps/simulator/package.json ./apps/simulator/package.json
COPY packages/shared/package.json ./packages/shared/package.json

RUN npm ci

COPY apps/chat ./apps/chat
COPY packages/shared ./packages/shared

CMD ["npm", "run", "start", "--workspace=@fleet/chat"]
