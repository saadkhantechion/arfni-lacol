#!/bin/sh
set -eu
log=$(mktemp)
trap 'rm -f "$log"' EXIT
docker compose --profile spark exec -T spark-master timeout 120 /opt/spark/bin/spark-submit \
  --master spark://spark-master:7077 --conf spark.driver.host=spark-master \
  --class org.apache.spark.examples.SparkPi /opt/spark/examples/jars/spark-examples.jar 8 >"$log" 2>&1 ||
  { tail -50 "$log"; exit 1; }
grep 'Pi is roughly' "$log"
