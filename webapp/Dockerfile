FROM node:24-alpine AS build
WORKDIR /app
COPY package.json package-lock.json ./
RUN npm ci --no-audit --no-fund
COPY . .
RUN npm run build

# Le serveur n'utilise que Node : aucune dépendance npm en production.
FROM node:24-alpine
WORKDIR /app
ENV NODE_ENV=production PORT=8787 DATA_FILE=/data/souffle.db
COPY package.json ./
COPY server ./server
COPY src/lib/themes.ts src/lib/types.ts ./src/lib/
COPY --from=build /app/dist ./dist
RUN mkdir /data && chown node:node /data
USER node
VOLUME /data
EXPOSE 8787
HEALTHCHECK --interval=30s --timeout=4s --start-period=5s --start-interval=1s CMD wget -qO- http://127.0.0.1:8787/api/health || exit 1
CMD ["node", "server/main.ts"]
