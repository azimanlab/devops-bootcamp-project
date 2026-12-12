# Stage 1: Build static bundle with Node.js (runs preflight tests first)
FROM node:22-alpine AS build
WORKDIR /app

COPY package*.json ./
RUN npm ci

COPY . .
RUN npm test && npm run build

# Stage 2: Serve static files with lightweight Nginx
FROM nginx:stable-alpine AS final
COPY --from=build /app/dist/ /usr/share/nginx/html/
EXPOSE 80
CMD ["nginx", "-g", "daemon off;"]
