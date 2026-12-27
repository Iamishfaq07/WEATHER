FROM node:24-slim AS build
WORKDIR /srv
COPY . .
ENV API_URL=http://api:8090 STANDALONE=1
RUN --mount=type=secret,id=ca_bundle \
    if [ -f /run/secrets/ca_bundle ]; then export NODE_EXTRA_CA_CERTS=/run/secrets/ca_bundle; fi; \
    npm ci && npm run build && \
    mv public .next/standalone/ && mv .next/static .next/standalone/.next/

FROM node:24-slim
WORKDIR /srv
COPY --from=build --chown=node:node /srv/.next/standalone ./
ENV HOSTNAME=0.0.0.0 PORT=3000
USER node
CMD ["node","server.js"]
