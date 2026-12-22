FROM golang:1.27-alpine AS build
WORKDIR /src
COPY app .
RUN go vet ./... && CGO_ENABLED=0 go build -trimpath -ldflags "-s -w" -o /hello .

FROM gcr.io/distroless/static-debian12:nonroot
COPY --from=build /hello /hello
EXPOSE 8080
ENTRYPOINT ["/hello"]
