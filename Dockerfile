# syntax=docker/dockerfile:1

# Builds glow from a commit of a Git repository, for every platform given to
# --platform, and outputs, for each, the binary, its shell completions, its
# man page, README.md and LICENSE:
#
#   docker buildx build \
#     --platform linux/amd64,darwin/arm64 \
#     --build-arg GLOW_REF=<commit> --build-arg GLOW_VERSION=<version> \
#     --output type=local,dest=dist .
#
# writes dist/linux_amd64/ and dist/darwin_arm64/. The build runs on the build
# host's platform and cross-compiles: no emulation is needed.

ARG GO_VERSION=1.27

# The sources, once for all the platforms.
FROM --platform=$BUILDPLATFORM golang:${GO_VERSION} AS source
ARG GLOW_REPO=https://github.com/Th3Gu1t/glow.git
ARG GLOW_REF
ADD --keep-git-dir=true ${GLOW_REPO}#${GLOW_REF} /src
WORKDIR /src
RUN --mount=type=cache,target=/go/pkg/mod go mod download

# The shell completions and the man page, as glow's own releases have them.
FROM source AS docs
RUN --mount=type=cache,target=/go/pkg/mod \
    --mount=type=cache,target=/root/.cache/go-build \
    mkdir -p /docs/completions /docs/manpages && \
    go run . completion bash >/docs/completions/glow.bash && \
    go run . completion zsh >/docs/completions/glow.zsh && \
    go run . completion fish >/docs/completions/glow.fish && \
    go run . man | gzip -c >/docs/manpages/glow.1.gz && \
    cp README.md LICENSE /docs/

# The binary, for each platform.
FROM source AS build
ARG TARGETOS
ARG TARGETARCH
ARG TARGETVARIANT
# The version glow --version prints.
ARG GLOW_VERSION=asciidoc
RUN --mount=type=cache,target=/go/pkg/mod \
    --mount=type=cache,target=/root/.cache/go-build \
    commit=$(git rev-parse HEAD) && \
    date=$(git log -1 --format=%cI) && \
    exe=glow && if [ "$TARGETOS" = windows ]; then exe=glow.exe; fi && \
    CGO_ENABLED=0 GOOS=$TARGETOS GOARCH=$TARGETARCH GOARM=${TARGETVARIANT#v} \
    go build -trimpath -buildvcs=false \
      -ldflags "-s -w -X main.Version=${GLOW_VERSION} -X main.CommitSHA=${commit} -X main.CommitDate=${date}" \
      -o /out/$exe .

FROM scratch
COPY --from=docs /docs/ /
COPY --from=build /out/ /
