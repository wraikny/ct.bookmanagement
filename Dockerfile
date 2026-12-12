# syntax=docker/dockerfile:1

# dev: development image with JDK and tools. Source code is bind-mounted
# by Docker Compose, so it is not copied into this image.
FROM eclipse-temurin:21-jdk-jammy AS dev
RUN apt-get update \
 && apt-get install -y --no-install-recommends git curl \
 && rm -rf /var/lib/apt/lists/*
RUN useradd --create-home --shell /bin/bash vscode \
 && mkdir -p /workspace \
 && chown vscode:vscode /workspace
WORKDIR /workspace
USER vscode
CMD ["sleep", "infinity"]

# build: intermediate stage that produces the executable jar.
# The build must stay self-contained: jOOQ code generation should not
# require a running database (see issue #3).
FROM dev AS build
COPY --chown=vscode:vscode gradlew settings.gradle.kts build.gradle.kts ./
COPY --chown=vscode:vscode gradle ./gradle
RUN --mount=type=cache,target=/home/vscode/.gradle,uid=1000,gid=1000 \
    ./gradlew dependencies --no-daemon
COPY --chown=vscode:vscode src ./src
RUN --mount=type=cache,target=/home/vscode/.gradle,uid=1000,gid=1000 \
    ./gradlew bootJar --no-daemon

# runtime: JRE and the jar only, for pre-submission verification.
FROM eclipse-temurin:21-jre-jammy AS runtime
RUN useradd --system --home /app app
WORKDIR /app
COPY --from=build /workspace/build/libs/app.jar ./app.jar
USER app
EXPOSE 8080
ENTRYPOINT ["java", "-jar", "app.jar"]
