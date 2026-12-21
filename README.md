# arfni-lacol

Local development on macOS with Docker Compose. All services share the
`arfni-lacol_default` bridge. Docker selects native ARM64 images on Apple Silicon.
No Kubernetes resources are needed.

| Profile | Services | Start | Verify |
| --- | --- | --- | --- |
| core (default) | PostgreSQL with pgvector, MongoDB, Redis, Floci | `make up` | `make test` |
| data | Kafka, Spark master and worker | `make up PROFILE=data` | `make test-data` |
| aws | Floci for local AWS development | `make up PROFILE=aws` | `make test-aws` |

## Install and start

Install Xcode Command Line Tools (`xcode-select --install`) for Make if missing.
Start Rancher Desktop with dockerd (moby) or Docker Desktop. Use Docker Compose
v2.20.3 or newer with include support. Check that `docker version` shows a
server and `docker compose version` works. Run from the project root.

```sh
make init       # generate .env once with random passwords using openssl
make config     # validate all modules
make up         # pull missing images and wait for healthy services
make ps
make test       # authenticated writes, reads and cleanup on all four services
```

Edit occupied host ports in `.env` and rerun the relevant start command. Keep this file private
and backed up. Shell variables override matching Compose settings. Database users
and the vector extension are initialized on empty volumes only. Changing a
password in .env alone cannot rotate an existing database credential.

## Connect to core services

Use 127.0.0.1 from macOS and service names inside the bridge. Published ports
are loopback only. The table shows defaults.

| Profile | Host port | Docker address | Login settings in .env |
| --- | --- | --- | --- |
| postgres | 5432 | postgres:5432 | POSTGRES_USER, POSTGRES_PASSWORD, POSTGRES_DB |
| mongo | 27017 | mongo:27017 | MONGO_INITDB_ROOT_USERNAME and MONGO_INITDB_ROOT_PASSWORD with authSource=admin |
| redis | 6379 | redis:6379 | REDIS_PASSWORD |
| floci | 4566 | floci:4566 | Use test for both AWS keys and us-east-1 for the region |

Use http://127.0.0.1:4566 for S3 with path-style addressing. The core and
aws profiles share one Floci instance and the same buckets.

## Operations

```sh
make stop
make up PROFILE=postgres
docker compose --profile mongo --profile redis up -d --wait
make logs SERVICE=mongo
make restart SERVICE=redis
make stop PROFILE=postgres
make start             # start the full core profile
make test RECREATE=1   # interrupts all four containers to verify persistence
make down              # remove ALL profiles and network, keep volumes
```

Profiles select which services to start. Already running services stay up.
`make stop` stops core only. Use `make stop PROFILE=data` or
`make stop PROFILE=aws` to stop the data services or Floci respectively. Stopping Floci also stops core S3 access.

To start or stop all seven containers together, run the corresponding command.

```sh
docker compose --profile core --profile data up -d --wait
make test-all
docker compose --profile core --profile data stop
```

Tests use a random probe name
printed at startup and remove their records on success. Interrupted tests may
leave a probe under that name.

Each service owns its named volumes and image tag in
`services/<name>/compose.yaml`. Redis uses append-only persistence.
Avoid `docker compose --profile core down -v` unless intentionally erasing data.
Before upgrades, back up the data and check migration requirements. Update
the relevant image tag, then run `make config`, `make pull`, `make up` and
`make test`. For startup failures check `make ps` and `make logs SERVICE=floci`
(substitute the affected service). The root compose.yaml includes each module.

## Phase 2 · Kafka and Spark

The default Make profile remains core. Select data for both additions or use
kafka and spark independently. These commands leave running core services alone.

```sh
make up PROFILE=data
make test-data
make stop PROFILE=data
make up PROFILE=kafka
make test-kafka
make up PROFILE=spark
make test-spark
make logs PROFILE=spark SERVICE=spark-worker
```

Kafka 4.1.1 runs one combined KRaft broker/controller. Use `127.0.0.1:9092`
from macOS and `kafka:29092` on the Compose network. KAFKA_PORT adjusts both
the host binding and advertised host address. The kafka_data volume holds
records and cluster metadata. Keep the cluster ID stable. The test creates a
temporary topic, sends and reads one message, then deletes the topic. Run
`make test-kafka RECREATE=1` to recreate the broker between send and read.
This interrupts Kafka clients. Replication is one and listeners use plaintext
without authentication. Keep the network limited to trusted local workloads.

Spark 4.0.1 runs a [master](http://127.0.0.1:8080) and one
[worker](http://127.0.0.1:8081). Use these direct links from the Mac because
Spark UI links can point to Docker DNS names. The worker offers two cores and
2 GiB by default. Adjust SPARK_WORKER_CORES, SPARK_WORKER_MEMORY,
SPARK_MASTER_UI_PORT or SPARK_WORKER_UI_PORT in .env and rerun
`make up PROFILE=spark`. The spark_work volume stores worker files subject to
automatic cleanup. Store lasting results separately.

The master RPC endpoint stays internal. Submit from the master container so
executors can reach the driver. The smoke test runs this example.

```sh
docker compose --profile spark exec spark-master /opt/spark/bin/spark-submit \
  --master spark://spark-master:7077 --conf spark.driver.host=spark-master \
  --class org.apache.spark.examples.SparkPi /opt/spark/examples/jars/spark-examples.jar 8
```

Use `make test` for core and `make test-data` for Kafka and Spark.
`make down` removes containers across all profiles while retaining named volumes.

## Local AWS development

Run `make up PROFILE=aws` and `make test-aws`. See the
[Floci setup and CLI examples](services/floci/README.md) for S3, Kinesis,
SQS, SNS and DynamoDB. The core test covers S3. The AWS test covers all five APIs.
