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
COPY samples/ /samples/
RUN dart format --output=none --set-exit-if-changed lib test \
 && flutter analyze \
 && flutter test

FROM app AS panel
RUN cd web/fonts \
 && cut -d' ' -f3 SHA256SUMS > fonts.txt \
 && grep -oE '(notocoloremoji|notosanssymbols2?)/v[0-9]+/[A-Za-z0-9_.-]+woff2' \
      /flutter/bin/cache/flutter_web_sdk/lib/ui/src/engine/font_fallback_data.dart | LC_ALL=C sort -u | diff - fonts.txt \
 && xargs -I{} curl -fsS --retry 3 --create-dirs -o {} https://fonts.gstatic.com/s/{} < fonts.txt \
 && sha256sum --quiet -c SHA256SUMS \
 && rm fonts.txt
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

FROM rust:1.100.1-slim-trixie AS verifier
ARG WASM_BINDGEN_VERSION=0.2.130
ADD --checksum=sha256:9687f3bb551b9f66f37ed32a40d7913a00f7962db653054e56857bc306c3227f \
    https://github.com/wasm-bindgen/wasm-bindgen/releases/download/${WASM_BINDGEN_VERSION}/wasm-bindgen-${WASM_BINDGEN_VERSION}-x86_64-unknown-linux-musl.tar.gz \
    /tmp/wasm-bindgen.tgz
RUN tar -xzf /tmp/wasm-bindgen.tgz -C /usr/local/bin --strip-components=1 \
 && rustup target add wasm32-unknown-unknown x86_64-unknown-linux-musl
WORKDIR /verifier
COPY verifier/Cargo.toml verifier/Cargo.lock ./
COPY verifier/src/ src/
RUN cargo build --locked --release --bin inspecttrail-verify --target x86_64-unknown-linux-musl \
 && cargo build --locked --release --lib --target wasm32-unknown-unknown \
 && wasm-bindgen --target web --no-typescript --out-dir /page \
      target/wasm32-unknown-unknown/release/inspecttrail_verifier.wasm
COPY verifier/web/ /page/

FROM scratch AS verify
COPY --from=verifier /verifier/target/x86_64-unknown-linux-musl/release/inspecttrail-verify /
ENTRYPOINT ["/inspecttrail-verify"]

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
COPY --from=verifier /page/ wwwroot/verify/
RUN mkdir /keys && chown app:app /keys
ENV ASPNETCORE_HTTP_PORTS=8080
USER app
EXPOSE 8080
ENTRYPOINT ["dotnet", "InspectTrail.Api.dll"]
