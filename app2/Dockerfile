FROM node:22-alpine

WORKDIR /usr/src/app

# Copy only the manifests first so the dependency layer is cached
# until package*.json actually changes.
COPY package*.json ./
RUN npm ci --omit=dev

COPY . .

# Don't run as root inside the container.
USER node

ENV PORT=8192
EXPOSE 8192
CMD ["node", "index.js"]
