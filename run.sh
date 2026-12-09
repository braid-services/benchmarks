#!/bin/sh
# Runs the four benchmarks braid.services shows, one library at a time, and
# writes Go's benchmark output to stdout after the date, this repository's
# commit, the Go version and each library's version. Run it on a quiet
# machine with Go 1.27:
#
#	sh run.sh > new.txt
set -eu
cd "$(dirname "$0")"
export GOWORK=off

date -u '+date: %Y-%m-%d'
printf 'suite: %s\n' "$(git rev-parse --verify -q HEAD || echo unknown)"
go version
go list -m braid.services/proc ergo.services/ergo github.com/anthdm/hollywood github.com/tochemey/goakt/v4 github.com/asynkron/protoactor-go
# One package at a time, so the libraries never contend for the same cores.
go test -p=1 -run='^$' -bench='^Benchmark(Local|Remote)(Send|Request)$' -benchtime=500ms -count=5 \
	./proc ./ergo ./hollywood ./goakt ./protoactor
