FROM --platform=$BUILDPLATFORM golang:1.27 AS builder-deps
LABEL maintainer="Pico Maintainers <hello@pico.sh>"

ARG TARGETOS
ARG TARGETARCH
ARG BUILDARCH

WORKDIR /app

RUN apt-get update && apt-get install -y --no-install-recommends git ca-certificates \
    && if [ "$BUILDARCH" != "$TARGETARCH" ]; then \
        case "$TARGETARCH" in \
            arm64) apt-get install -y --no-install-recommends gcc-aarch64-linux-gnu libc6-dev-arm64-cross ;; \
            amd64) apt-get install -y --no-install-recommends gcc-x86-64-linux-gnu libc6-dev-amd64-cross ;; \
        esac; \
    fi \
    && rm -rf /var/lib/apt/lists/*

COPY go.* ./

RUN go mod download

FROM builder-deps AS builder

COPY . .

ENV CGO_ENABLED=1
ENV LDFLAGS="-s -w"

RUN case "${BUILDARCH}:${TARGETARCH}" in \
        amd64:arm64) export CC=aarch64-linux-gnu-gcc ;; \
        arm64:amd64) export CC=x86_64-linux-gnu-gcc ;; \
    esac \
    && GOOS="$TARGETOS" GOARCH="$TARGETARCH" go build -ldflags "$LDFLAGS" -o /go/bin/patchbin ./cmd/patchbin

FROM debian:bookworm-slim AS release

WORKDIR /app
ENV TERM="xterm-256color"

RUN apt-get update && apt-get install -y ca-certificates && rm -rf /var/lib/apt/lists/*

COPY --from=builder /go/bin/patchbin ./patchbin

CMD ["/app/patchbin"]
