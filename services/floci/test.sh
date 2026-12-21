#!/bin/sh
set -eu
[ "$AWS_ENDPOINT_URL" = http://floci:4566 ]
id=probe-$(cat /proc/sys/kernel/random/uuid)
echo "$id"
call() { aws --output text "$@"; }
cleanup() {
  set +e
  [ -z "${sub:-}" ] || call sns unsubscribe --subscription-arn "$sub"
  [ -z "${topic:-}" ] || call sns delete-topic --topic-arn "$topic"
  [ -z "${queue:-}" ] || call sqs delete-queue --queue-url "$queue"
  call kinesis delete-stream --stream-name "$id" >/dev/null
  call dynamodb delete-table --table-name "$id" >/dev/null
  call s3 rb "s3://$id" --force
}
trap cleanup EXIT
call s3 mb "s3://$id"
echo "$id" > /tmp/value
call s3 cp /tmp/value "s3://$id/value"
[ "$(call s3 cp "s3://$id/value" -)" = "$id" ]
echo 'S3 passed'
call dynamodb create-table --table-name "$id" --attribute-definitions AttributeName=pk,AttributeType=S --key-schema AttributeName=pk,KeyType=HASH --billing-mode PAY_PER_REQUEST >/dev/null
call dynamodb wait table-exists --table-name "$id"
call dynamodb put-item --table-name "$id" --item "pk={S=$id}"
[ "$(call dynamodb get-item --consistent-read --table-name "$id" --key "pk={S=$id}" --query Item.pk.S)" = "$id" ]
echo 'DynamoDB passed'
call kinesis create-stream --stream-name "$id" --shard-count 1
call kinesis wait stream-exists --stream-name "$id"
shard=$(call kinesis put-record --stream-name "$id" --partition-key a --data fileb:///tmp/value --query ShardId)
it=$(call kinesis get-shard-iterator --stream-name "$id" --shard-id "$shard" --shard-iterator-type TRIM_HORIZON --query ShardIterator)
[ "$(call kinesis get-records --shard-iterator "$it" --query 'Records[0].Data')" = "$(base64 /tmp/value)" ]
echo 'Kinesis passed'
queue=$(call sqs create-queue --queue-name "$id" --query QueueUrl)
arn=$(call sqs get-queue-attributes --queue-url "$queue" --attribute-names QueueArn --query Attributes.QueueArn)
topic=$(call sns create-topic --name "$id" --query TopicArn)
sub=$(call sns subscribe --topic-arn "$topic" --protocol sqs --notification-endpoint "$arn" --attributes RawMessageDelivery=true --query SubscriptionArn)
call sns publish --topic-arn "$topic" --message "$id" >/dev/null
[ "$(call sqs receive-message --queue-url "$queue" --wait-time-seconds 5 --query 'Messages[0].Body')" = "$id" ]
echo 'SNS to SQS passed'
