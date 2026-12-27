.PHONY: fmt-check build-zig build-gleam build test-sql test-zig test-gleam test-matrix verify clean

fmt-check:
	zig fmt --check zig
	cd gleam && gleam format --check
	sh -n sql/run.sh sql/_lib/run_sql.sh sql/*/run.sh

build-zig:
	cd zig && zig build

build-gleam:
	cd gleam && gleam export escript

build: build-zig build-gleam

test-sql:
	EFP_LANGS=sql python3 -m unittest discover -s tests -v

test-zig:
	cd zig && zig build test --summary all

test-gleam:
	cd gleam && gleam test

test-matrix: build
	python3 -m unittest discover -s tests -v

verify: fmt-check test-zig test-gleam test-matrix

clean:
	rm -rf zig/zig-out zig/.zig-cache gleam/build gleam/efp
	find tests -name '__pycache__' -type d -exec rm -rf {} +
