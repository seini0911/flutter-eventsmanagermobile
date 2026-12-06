# syntax=docker/dockerfile:1
# JOSENT backend: one static binary (api | worker | migrate) on a minimal,
# non-root image with no shell. Build: docker build -t josent-backend .

FROM golang:1.27-alpine AS build
WORKDIR /src
# Dependencies first, so code changes do not re-download modules.
COPY go.mod go.sum ./
RUN --mount=type=cache,target=/go/pkg/mod go mod download
COPY . .
ARG VERSION=dev
RUN --mount=type=cache,target=/go/pkg/mod --mount=type=cache,target=/root/.cache/go-build \
    CGO_ENABLED=0 GOOS=linux go build -trimpath \
      -ldflags "-s -w -X github.com/seini0911/flutter-eventsmanagermobile/backend/internal/app.Version=${VERSION}" \
      -o /out/josent ./cmd/josent

# Test stage: docker build --target test . (needs no database: DB tests skip)
FROM build AS test
RUN --mount=type=cache,target=/go/pkg/mod --mount=type=cache,target=/root/.cache/go-build go vet ./... && go test ./...

FROM gcr.io/distroless/static-debian13:nonroot AS runtime
COPY --from=build /out/josent /josent
USER nonroot:nonroot
EXPOSE 8080
ENTRYPOINT ["/josent"]
CMD ["api"]
