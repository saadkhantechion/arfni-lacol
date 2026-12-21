#!/bin/sh
set -eu
topic=probe-$(openssl rand -hex 8)
kafka() {
  tool=$1
  shift
  docker compose --profile kafka exec -T kafka "/opt/kafka/bin/kafka-$tool.sh" --bootstrap-server kafka:29092 --topic "$topic" "$@"
}
kafka topics --create --partitions 1 --replication-factor 1
trap 'kafka topics --delete </dev/null' EXIT
echo "$topic" | kafka console-producer
if [ "${RECREATE:-0}" = 1 ]; then
  docker compose --profile kafka up -d --force-recreate --wait --wait-timeout 150 kafka
fi
message=$(kafka console-consumer --from-beginning --max-messages 1 --timeout-ms 20000)
[ "$message" = "$topic" ]
echo "Kafka round trip passed"
