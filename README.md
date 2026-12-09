# benchmarks

[proc](https://braid.services/proc) beside four other actor libraries for
Go, as [braid.services](https://braid.services) shows it. This repository
holds the code that measures them and every sample behind the published
numbers, so you can run the same benchmarks on your own machine.

## Reading the published numbers

Median of five runs on an Apple M3 Max with Go 1.27.3 (macOS arm64),
4 December 2026:

| Library | Local send | Local call | Remote send | Remote call |
| --- | ---: | ---: | ---: | ---: |
| proc | 17.0M msg/s | 0.85 µs | 3.0M msg/s | 37.3 µs |
| Ergo v3 | 4.7M msg/s | 3.28 µs | 1.8M msg/s | 47.6 µs |
| Hollywood | 15.4M msg/s | 2.56 µs | 4.6M msg/s | 38.2 µs |
| GoAkt | 10.6M msg/s | 0.63 µs | 1.9M msg/s | 36.6 µs |
| Proto.Actor | 4.7M msg/s | 2.55 µs | 3.0M msg/s | 56.1 µs |

Send counts the messages the receiver handles per second (higher is
better). Call times a request and its reply (lower is better).
[`results.txt`](results.txt) holds every sample and the versions measured:

| Library | Version |
| --- | --- |
| [proc](https://github.com/braid-services/proc) | [4a94fa7](https://github.com/braid-services/proc/commit/4a94fa787785204a17262e1b7a9089079629966c), a development build |
| [Ergo](https://ergo.services) | 3.3.0, module version v1.999.330 |
| [Hollywood](https://github.com/anthdm/hollywood) | v1.0.5 |
| [GoAkt](https://github.com/tochemey/goakt) | v4.5.6 |
| [Proto.Actor](https://github.com/asynkron/protoactor-go) | its development branch at 288962e, since it has no release tags |

The drivers come from the benchmark suite of grpcproc, proc's predecessor,
at [de3fcf2](https://github.com/floatdrop/grpcproc/tree/de3fcf2cdf56f1f9cdaf8106dac0015cba1cf671/benchmarks).
`results.txt` was taken with that suite, so its packages are named under
`github.com/floatdrop/grpcproc`. The drivers here are the same, with proc's
driver adapted to proc's API.

## What each benchmark measures

One sender, one receiver, one 64-bit integer per message.

- **Send** is throughput end to end. The timer stops when the receiver has
  counted every message, not when the sender has queued them.
- **Request** is one caller waiting for each reply.
- **Local** runs both processes on one node. **Remote** runs them on two
  nodes over TCP on loopback, with the connection warmed up before timing.
  That is one machine, not a network between hosts.

Each library is used the way its docs show it:

- Every library sends `wrapperspb.Int64Value`, because Hollywood and
  Proto.Actor need protobuf to go remote. Ergo's network registers struct
  values and not pointers, so it sends a struct holding the same `int64`.
- GoAkt finds the remote actor with the public `PID.RemoteLookup` and
  reaches it through its remoting client, as an application would.
- Ergo's nodes find each other through its embedded registrar, the default,
  each on a port of its own rather than the shared 4499.

Two settings differ from the defaults:

- proc's gRPC server fixes both flow-control windows at 1 MiB, as
  [proc's design notes](https://github.com/braid-services/proc/blob/main/docs/DESIGN.md#delivery-and-errors)
  advise. By default gRPC grows the window from an estimate of the
  bandwidth, and on a busy link the estimate pings the dialer on nearly
  every round trip.
- Ergo runs with its software keepalive off. With it on, parallel remote
  requests timed out in 8 runs of 16. Each connection's flusher arms one
  `time.AfterFunc` timer, and on Go 1.26.0 and 1.27.1 a `Reset` of it is now
  and then lost when more than one P runs. A batch of calls then waits for
  the 15 s keepalive, past Ergo's 5 s call timeout. The keepalive sends
  nothing while messages flow, so the numbers are still Ergo's.

Each library is its own package, so each runs in its own test binary.
Hollywood and Proto.Actor both register a protobuf file named `actor.proto`,
and those cannot share a binary. Separate binaries also keep one library's
globals out of another's numbers. Proto.Actor, for one, replaces gRPC's
logger.

## Running the benchmarks

You need Go 1.27 and a quiet machine. Each benchmark runs for half a
second, so anything else busy on the machine moves its numbers.

```sh
git clone https://github.com/braid-services/benchmarks
cd benchmarks
sh run.sh > new.txt
```

`run.sh` runs one library at a time, each benchmark five times, and takes
about two minutes. It writes the date, this repository's commit, the Go
version and every library's version above the samples.

`go test -bench . ./...` also runs `RemoteRequestParallel`, many callers
against one echo, which braid.services leaves out.

## Comparing your run with the published one

[benchstat](https://pkg.go.dev/golang.org/x/perf/cmd/benchstat) compares
two runs once their packages share names, and once it skips what tells the
runs apart:

```sh
sed 's|^pkg: .*/benchmarks/|pkg: |' results.txt > published.txt
sed 's|^pkg: .*/benchmarks/|pkg: |' new.txt > mine.txt
go run golang.org/x/perf/cmd/benchstat@latest -ignore date,suite,cpu,goos,goarch published.txt mine.txt
```

Your machine's numbers will differ from an M3 Max's. Compare the libraries
with one another within your own run.

## Measuring another revision of proc

```sh
go get braid.services/proc@main
sh run.sh > new.txt
```

If proc's API has changed since the revision `go.mod` names, adapt
`proc/proc_test.go` to it, and leave its timed loops as they are.

## License

MIT, as [LICENSE](LICENSE) says.
