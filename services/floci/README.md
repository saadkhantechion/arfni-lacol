# Local AWS development with Floci

Run from the repository root. The aws profile starts one Floci 2.7.0
container. The CLI runs in a disposable container using dummy credentials.
It needs no local AWS installation, account or mounted AWS configuration.

```sh
make up PROFILE=aws
make test-aws
make aws ARGS="s3 ls"
make aws ARGS="kinesis list-streams"
make aws ARGS="sqs list-queues"
make aws ARGS="sns list-topics"
make aws ARGS="dynamodb list-tables"
make logs PROFILE=aws
make stop PROFILE=aws
```

The test writes and reads an S3 object, DynamoDB item and Kinesis record,
then publishes an SNS message to an SQS subscription and receives it.
It cleans up its uniquely named resources on exit.

## Application settings

Set these for the local development process only. For SDKs that ignore
AWS_ENDPOINT_URL, specify the endpoint directly on each client.

```dotenv
AWS_ENDPOINT_URL=http://127.0.0.1:4566
AWS_REGION=us-east-1
AWS_DEFAULT_REGION=us-east-1
AWS_ACCESS_KEY_ID=test
AWS_SECRET_ACCESS_KEY=test
```

Use http://floci:4566 from containers on arfni-lacol_default. Configure S3
path-style addressing. If port 4566 is busy, set FLOCI_PORT in the root .env,
rerun make up PROFILE=aws and update the host URL. The internal port stays fixed.
Check health with `curl http://127.0.0.1:4566/_localstack/health`.

The floci_data volume stores emulator state under /app/data. RustFS on
port 9000 has independent buckets. Keep real credentials and sensitive data
out of this emulator. No Docker socket is mounted. Features that launch
additional containers are outside this setup.
