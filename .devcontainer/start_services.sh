#!/usr/bin/env bash
# Starts Elasticsearch and Redis as the session user (hooks have no sudo), on
# the loopback addresses only. Idempotent: post_create.sh and post_start.sh
# both call it. Logs: /tmp/elasticsearch/logs/ and /tmp/redis/redis.log.
set -euo pipefail

# The Elasticsearch port of spec/spec_helper.rb and docker-compose.yml, and
# the Redis port of Redis.new.
ES_PORT=9250
REDIS_PORT=6379
# The heap of CI is 500m. A remote nano pod has 2 GiB for everything.
ES_HEAP=512m

ES_HOME=/opt/elasticsearch
# Not in the home folder: in a remote session it is an NFS mount, which
# Elasticsearch does not support for its data. The specs keep no data.
ES_DIR=/tmp/elasticsearch
ES_PID_FILE="$ES_DIR/elasticsearch.pid"
REDIS_DIR=/tmp/redis

# post_create.sh and post_start.sh can run at the same time on a new
# container, and two Elasticsearch nodes on one data folder fail. The daemons
# start with fd 9 closed (9>&-): otherwise they keep the lock for as long as
# they run, and every later run hangs here.
mkdir -p "$ES_DIR" "$REDIS_DIR"
exec 9> "$ES_DIR/.start.lock"
flock 9

# A failed Elasticsearch start below must not leave Redis down, so remember a
# Redis failure instead of exiting.
redis_failed=0
if ! redis-cli -h 127.0.0.1 -p "$REDIS_PORT" ping > /dev/null 2>&1; then
  redis-server --daemonize yes --bind 127.0.0.1 -::1 --port "$REDIS_PORT" \
    --dir "$REDIS_DIR" --logfile "$REDIS_DIR/redis.log" > /dev/null 9>&- \
    || redis_failed=1
fi

es_ready() {
  curl -fs -o /dev/null --max-time 5 \
    "http://127.0.0.1:$ES_PORT/_cluster/health?wait_for_status=yellow&timeout=1s"
}

if ! es_ready; then
  # A container stop kills Elasticsearch but leaves its PID file behind, and
  # PIDs start again from 1. A live java process is a node that still starts.
  if [[ -f "$ES_PID_FILE" ]]; then
    old_pid="$(cat "$ES_PID_FILE")"
    if [[ "$(cat "/proc/$old_pid/comm" 2> /dev/null || true)" != "java" ]]; then
      rm -f "$ES_PID_FILE"
    fi
  fi
  if [[ ! -f "$ES_PID_FILE" ]]; then
    # The settings of docker-compose.yml, plus: machine learning off (the
    # Dockerfile removes its binaries), no GeoIP download from the internet,
    # and no read-only indices when the laptop disk is almost full.
    # eatmydata makes fsync a no-op. The specs create and delete indices for
    # each example, and with an fsync of about 10 ms on a laptop disk the
    # suite took 56 minutes. A crash can lose only the data of the specs.
    ES_JAVA_OPTS="-Xms$ES_HEAP -Xmx$ES_HEAP" eatmydata "$ES_HOME/bin/elasticsearch" -d \
      -p "$ES_PID_FILE" \
      -E discovery.type=single-node \
      -E xpack.security.enabled=false \
      -E network.host=_local_ \
      -E http.port="$ES_PORT" \
      -E path.data="$ES_DIR/data" \
      -E path.logs="$ES_DIR/logs" \
      -E xpack.ml.enabled=false \
      -E ingest.geoip.downloader.enabled=false \
      -E cluster.routing.allocation.disk.threshold_enabled=false \
      > /dev/null 9>&-
  fi
  # A remote nano pod has 1 CPU, where the first start is slow.
  for _ in $(seq 1 180); do
    es_ready && break
    sleep 1
  done
  if ! es_ready; then
    echo "start_services: Elasticsearch does not answer on port $ES_PORT." \
      "See $ES_DIR/logs/elasticsearch.log." >&2
    exit 1
  fi
fi

exit "$redis_failed"
