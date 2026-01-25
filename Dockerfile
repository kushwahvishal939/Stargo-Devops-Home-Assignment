FROM gcr.io/distroless/base-debian12

WORKDIR /app
COPY server /app/server

EXPOSE 9090

ENTRYPOINT ["/app/server"]
