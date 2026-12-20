#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/../backend"
image=ydbplatform/local-ydb@sha256:9e46fd45875551a75bcf34d0bb9ca0baa1d8763a4ccf2070af45f4467c4b7402
container=$(docker run --rm -d --platform linux/amd64 -h localhost -p 127.0.0.1:2136:2136 \
  -e GRPC_PORT=2136 -e GRPC_TLS_PORT=2135 -e MON_PORT=8765 -e YDB_USE_IN_MEMORY_PDISKS=true "$image")
trap 'docker stop "$container" >/dev/null' EXIT
node --input-type=module <<'JS'
import {Driver} from '@ydbjs/core';
import {setTimeout as wait} from 'node:timers/promises';
for(let tries=0;;tries++){
  const driver=new Driver('grpc://localhost:2136/local');
  try {await driver.ready(AbortSignal.timeout(2000)); break}
  catch(error){if(tries>=40)throw error;await wait(1000)}
  finally{driver.close()}
}
JS
RUN_YDB_TEST=local npm test
