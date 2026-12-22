FROM node:24-bookworm-slim
WORKDIR /home/node
USER node
COPY --chown=node sign-in-emulator/package.json sign-in-emulator/package-lock.json ./
RUN npm ci --omit=optional --no-audit --no-fund
COPY --chown=node sign-in-emulator/firebase.json ./
ENV PATH=/home/node/node_modules/.bin:$PATH
EXPOSE 9099
CMD ["firebase", "emulators:start", "--only", "auth", "--project", "demo-inspecttrail"]
