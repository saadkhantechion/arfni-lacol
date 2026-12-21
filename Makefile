PROFILE ?= core
DC = docker compose --profile $(PROFILE)
ALL = docker compose --profile '*'

.PHONY: init config pull up down stop start restart ps logs test
init:
	@sh scripts/init.sh
config: init
	$(ALL) config --quiet
pull up: init
	$(DC) $@ $(if $(filter up,$@),-d --wait --wait-timeout 150,) $(SERVICE)
start: up
stop: init
	$(DC) stop $(SERVICE)
restart: stop
	$(DC) up -d --wait --wait-timeout 150 $(SERVICE)
down: init
	$(ALL) down
ps: init
	$(ALL) ps -a
logs: init
	$(DC) logs --tail 100 -f $(SERVICE)
test: init
	@sh scripts/test.sh

.PHONY: test-kafka test-spark test-data
test-kafka: init
	@sh scripts/test-kafka.sh
test-spark: init
	@sh scripts/test-spark.sh
test-data: test-kafka test-spark

.PHONY: aws test-aws test-all
test-all: test test-data test-aws
aws: init
	docker compose --profile aws-tools run --rm -T aws-cli $(ARGS)
test-aws: init
	docker compose --profile aws-tools run --rm -T --entrypoint /bin/sh aws-cli -s < services/floci/test.sh
