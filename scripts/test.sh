#!/bin/sh
set -eu
run() { docker compose --profile core exec -T "$@"; }
pg() {
  run postgres sh -c 'PGPASSWORD="$POSTGRES_PASSWORD" exec psql -h postgres -U "$POSTGRES_USER" -d "$POSTGRES_DB" -v ON_ERROR_STOP=1 -Atqc "$1"' sh "$1"
}
mongo() {
  run mongo sh -c 'exec mongosh --quiet --host mongo -u "$MONGO_INITDB_ROOT_USERNAME" -p "$MONGO_INITDB_ROOT_PASSWORD" --authenticationDatabase admin --eval "$1"' sh "$1"
}
redis() {
  run redis sh -c 'REDISCLI_AUTH="$REDIS_PASSWORD" exec redis-cli -h redis --raw "$@"' sh "$@"
}
s3() { docker compose --profile aws-tools run --rm -T aws-cli s3 "$@"; }
id=probe$(openssl rand -hex 8)
bucket=s3://$id
echo "Writing $id"
pg "CREATE TABLE $id (v vector(2)); INSERT INTO $id VALUES ('[3,4]')"
mongo "db.getSiblingDB('test').$id.insertOne({value:42})" >/dev/null
[ "$(redis SET "$id" 42)" = OK ]
s3 mb "$bucket"
printf 42 | s3 cp - "$bucket/value"
if [ "${RECREATE:-0}" = 1 ]; then
  docker compose --profile core up -d --force-recreate --wait --wait-timeout 150
fi
[ "$(pg "SELECT v <-> '[0,0]' FROM $id")" = 5 ]
pg "DROP TABLE $id"
echo 'PostgreSQL vector distance passed'
[ "$(mongo "db.getSiblingDB('test').$id.findOne().value")" = 42 ]
mongo "db.getSiblingDB('test').$id.drop()" >/dev/null
echo 'MongoDB document passed'
[ "$(redis GET "$id")" = 42 ]
redis DEL "$id" >/dev/null
echo 'Redis key passed'
[ "$(s3 cp "$bucket/value" -)" = 42 ]
s3 rm "$bucket/value"
s3 rb "$bucket"
echo 'S3 signed object request passed'
