# Static Go binary on an empty (scratch) image: a few MB, nothing else to patch.
FROM golang:1-alpine AS build
WORKDIR /src
COPY go.mod main.go ./
RUN CGO_ENABLED=0 go build -trimpath -ldflags="-s -w" -o /hello .

FROM scratch
LABEL org.opencontainers.image.source=https://github.com/ruamberg/local-linux-server
COPY --from=build /hello /hello
USER 65532:65532
EXPOSE 8080
ENTRYPOINT ["/hello"]
