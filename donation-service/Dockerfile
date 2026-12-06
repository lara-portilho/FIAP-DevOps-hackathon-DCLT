# syntax=docker/dockerfile:1
FROM golang:1.23-alpine AS builder

WORKDIR /app

COPY go.mod go.sum* ./
RUN go mod download

COPY . .
# go.sum ausente no repositório base: garante resolução das dependências se ainda não foi commitado
RUN go mod tidy
RUN CGO_ENABLED=0 GOOS=linux go build -trimpath -ldflags="-s -w" -o /donation-service .

# distroless: sem shell/gerenciador de pacotes, com CA certs (necessário para falar com o SQS), usuário não-root
FROM gcr.io/distroless/static-debian12:nonroot AS runner

COPY --from=builder /donation-service /donation-service

USER nonroot:nonroot
EXPOSE 8082

ENTRYPOINT ["/donation-service"]
