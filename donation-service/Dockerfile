# syntax=docker/dockerfile:1
FROM golang:1.26-alpine AS builder

WORKDIR /app

COPY go.mod go.sum ./
RUN go mod download

COPY . .
RUN CGO_ENABLED=0 GOOS=linux go build -trimpath -ldflags="-s -w" -o /donation-service .

# distroless: sem shell/gerenciador de pacotes, com CA certs (necessário para falar com o SQS), usuário não-root
FROM gcr.io/distroless/static-debian12:nonroot AS runner

COPY --from=builder /donation-service /donation-service

USER nonroot:nonroot
EXPOSE 8082

ENTRYPOINT ["/donation-service"]
