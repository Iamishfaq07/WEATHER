FROM node:24-slim
WORKDIR /srv
COPY package*.json ./
RUN --mount=type=secret,id=ca_bundle if [ -f /run/secrets/ca_bundle ]; then export NODE_EXTRA_CA_CERTS=/run/secrets/ca_bundle; fi; npm ci
COPY . .
ENV API_URL=http://api:8090
RUN npm run build
CMD ["npm","start","--","-H","0.0.0.0"]
