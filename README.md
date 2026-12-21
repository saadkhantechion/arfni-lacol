# arfni-lacol

Local development on macOS. Phase 1 runs four services on the shared
`arfni-lacol_default` bridge. Docker selects native ARM64 images on Apple Silicon.
No Kubernetes resources are needed.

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

Edit host ports in `.env` if occupied, then run `make up`. Keep this file private
and backed up. Shell variables override matching Compose settings. Database users
and the vector extension are initialized on empty volumes only. Changing a
password in .env alone cannot rotate an existing database credential.

## Connect

Use 127.0.0.1 from macOS and service names inside the bridge. Published ports
are loopback only. The table shows defaults.

| Profile | Host port | Docker address | Login settings in .env |
| --- | --- | --- | --- |
| postgres | 5432 | postgres:5432 | POSTGRES_USER, POSTGRES_PASSWORD, POSTGRES_DB |
| mongo | 27017 | mongo:27017 | MONGO_INITDB_ROOT_USERNAME and MONGO_INITDB_ROOT_PASSWORD with authSource=admin |
| redis | 6379 | redis:6379 | REDIS_PASSWORD |
| s3 | 9000 | s3:9000 | RUSTFS_ACCESS_KEY and RUSTFS_SECRET_KEY |
| s3 console | 9001 | s3:9001 | Same RustFS credentials |

Open the [RustFS console](http://127.0.0.1:9001). Configure S3 clients for
http://127.0.0.1:9000 with path-style addressing, us-east-1 and Signature V4.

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
make down              # remove project containers and network, keep volumes
```

Profiles select which services to start. Already running services stay up.
Use `make stop` first for an isolated selection. Tests use a random probe name
printed at startup and remove their records on success. Interrupted tests may
leave a probe under that name.

Each service owns its named volumes and image tag in
`services/<name>/compose.yaml`. Redis uses append-only persistence.
Avoid `docker compose --profile core down -v` unless intentionally erasing data.
Before upgrades, back up the data and check migration requirements. Update
the relevant image tag, then run `make config`, `make pull`, `make up` and
`make test`. For startup failures check `make ps` and `make logs SERVICE=s3`
(substitute the affected service). The root compose.yaml includes each module.
