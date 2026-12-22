FROM debian:trixie-20261218-slim AS flutter
RUN apt-get update \
 && apt-get install -y --no-install-recommends ca-certificates curl git unzip \
 && rm -rf /var/lib/apt/lists/*
ARG FLUTTER_VERSION=3.50.4
ARG FLUTTER_COMMIT=fd84ba6db81a704a5cc59ea539c3ecc244c930b3
ENV PATH=/flutter/bin:$PATH
RUN git clone --quiet --depth 1 --branch $FLUTTER_VERSION https://github.com/flutter/flutter.git /flutter \
 && test "$(git -C /flutter rev-parse HEAD)" = "$FLUTTER_COMMIT" \
 && flutter --disable-analytics \
 && flutter precache --web --no-android --no-ios --no-linux --no-macos --no-windows

FROM flutter AS app
WORKDIR /app
COPY app/pubspec.yaml app/pubspec.lock ./
RUN flutter pub get --enforce-lockfile
COPY app/ ./

FROM app AS app-check
RUN dart format --output=none --set-exit-if-changed lib test \
 && flutter analyze \
 && flutter test

FROM app AS panel
ARG CONFIG=local
ARG FIREBASE_JS_VERSION=13.4.0
ADD --checksum=sha256:5320122b348b6010b78e1f24fd5264d63031162a0f4f97cfb17f55d5049fee81 \
    https://registry.npmjs.org/firebase/-/firebase-${FIREBASE_JS_VERSION}.tgz /tmp/firebase.tgz
RUN grep -q "'$FIREBASE_JS_VERSION'" /root/.pub-cache/hosted/pub.dev/firebase_core_web-*/lib/src/firebase_sdk_version.dart \
 && mkdir web/firebase \
 && tar -xzf /tmp/firebase.tgz -C web/firebase --strip-components=1 package/firebase-app.js package/firebase-auth.js \
 && sed -i "s|https://www.gstatic.com/firebasejs/$FIREBASE_JS_VERSION/|./|" web/firebase/firebase-auth.js \
 && flutter build web --release --no-web-resources-cdn --target lib/main_panel.dart \
      --dart-define-from-file config/$CONFIG.json

FROM mcr.microsoft.com/dotnet/sdk:10.0 AS api
WORKDIR /source
COPY api/global.json api/Directory.Build.props ./
COPY api/src/InspectTrail.Api/InspectTrail.Api.csproj api/src/InspectTrail.Api/packages.lock.json src/InspectTrail.Api/
RUN dotnet restore src/InspectTrail.Api --locked-mode
COPY api/src/ src/
RUN dotnet publish src/InspectTrail.Api --no-restore -c Release -o /publish -p:UseAppHost=false -p:DebugType=None

FROM mcr.microsoft.com/dotnet/aspnet:10.0
WORKDIR /app
COPY --from=api /publish/ ./
COPY --from=panel /app/build/web/ wwwroot/
ENV ASPNETCORE_HTTP_PORTS=8080
USER app
EXPOSE 8080
ENTRYPOINT ["dotnet", "InspectTrail.Api.dll"]
