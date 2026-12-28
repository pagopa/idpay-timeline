#
# Native build
#
FROM ghcr.io/graalvm/native-image-community:25@sha256:0d936f32bb8acb5bc60c41b33e05f064d7a6aaf36b726538296c54949bd4a3c0 AS buildtime

WORKDIR /build
COPY mvnw pom.xml ./
COPY .mvn .mvn
COPY .git .git
COPY src src

RUN chmod +x ./mvnw && ./mvnw -Pnative -DskipTests native:compile

#
# Native runtime dependencies
# Distroless Debian 13 does not ship zlib, but the GraalVM native executable links to libz.so.1.
#
FROM debian:trixie-slim@sha256:faa19aad47c2bab02ff384beff2e98af8a452d6a089015a639b502e123d48979 AS runtimelibs

RUN apt-get update \
 && apt-get install -y --no-install-recommends zlib1g \
 && rm -rf /var/lib/apt/lists/*

RUN libpath="$(find /lib /usr/lib -name 'libz.so.1' | head -n 1)" \
 && libdir="$(dirname "${libpath}")" \
 && mkdir -p "/out${libdir}" \
 && cp -a "${libdir}"/libz.so.1* "/out${libdir}/"

#
# Native runtime
#
FROM gcr.io/distroless/base-debian13:nonroot@sha256:90ec1ffea069bc956aefca8e868eaf22db7126950e25fc63913c07a5c518ec75 AS runtime

WORKDIR /app
COPY --from=runtimelibs /out/ /
COPY --from=buildtime /build/target/idpay-timeline /app/idpay-timeline

EXPOSE 8080

# GraalVM native images cannot attach JVM agents such as Application Insights.
ENTRYPOINT ["/app/idpay-timeline"]
