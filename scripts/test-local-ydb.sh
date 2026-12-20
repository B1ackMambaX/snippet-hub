#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/../backend"
image=ydbplatform/local-ydb@sha256:9e46fd45875551a75bcf34d0bb9ca0baa1d8763a4ccf2070af45f4467c4b7402
container=$(docker run --rm -d --platform linux/amd64 -h localhost -p 127.0.0.1:2136:2136 \
  --health-interval=5s --health-timeout=10s --health-retries=18 \
  -e GRPC_PORT=2136 -e GRPC_TLS_PORT=2135 -e MON_PORT=8765 -e YDB_USE_IN_MEMORY_PDISKS=true "$image")
trap 'docker stop "$container" >/dev/null' EXIT

# Discovery может отвечать раньше, чем база готова создавать таблицы.
# Встроенный health check образа выполняет SELECT, CREATE TABLE и DROP TABLE.
echo 'Ожидание готовности локальной YDB...'
deadline=$((SECONDS + 120))
while (( SECONDS < deadline )); do
    status=$(docker inspect --format '{{.State.Health.Status}}' "$container")
    case $status in
        healthy)
            RUN_YDB_TEST=local npm test
            exit 0
            ;;
        unhealthy) break ;;
    esac
    sleep 2
done

echo 'Локальная YDB не прошла проверку готовности за отведённое время.' >&2
docker inspect --format '{{range .State.Health.Log}}{{println .Output}}{{end}}' "$container" >&2
exit 1
