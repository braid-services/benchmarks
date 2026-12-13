# benchmarks

[proc](https://braid.services/proc) beside four other actor libraries for
Go, as [braid.services](https://braid.services) shows it. This repository
holds the code that measures them and every sample behind the published
numbers, so you can run the same benchmarks on your own machine.

[Comparing actor libraries](https://braid.services/docs/compare) sets the
five side by side on everything but speed: messages, transport, restarts
and clustering, and what braid does not have.

## Reading the published numbers

Median of five runs on an Apple M3 Max with Go 1.27.3 (macOS arm64),
12 December 2026:

| Library | Local send | Local call | Remote send | Remote call |
| --- | ---: | ---: | ---: | ---: |
| proc | 16.7M msg/s | 0.66 µs | 5.9M msg/s | 34.1 µs |
| Ergo v3 | 5.0M msg/s | 3.28 µs | 1.8M msg/s | 47.2 µs |
| Hollywood | 15.4M msg/s | 2.46 µs | 4.6M msg/s | 37.4 µs |
| GoAkt | 10.2M msg/s | 0.62 µs | 1.9M msg/s | 35.9 µs |
| Proto.Actor | 5.2M msg/s | 2.76 µs | 3.0M msg/s | 55.0 µs |

Send counts the messages the receiver handles per second (higher is
better). Call times a request and its reply (lower is better).
[`results.txt`](results.txt) holds every sample and the versions measured:

| Library | Version |
| --- | --- |
| [proc](https://github.com/braid-services/proc) | [v0.5.0](https://github.com/braid-services/proc/releases/tag/v0.5.0) |
| [Ergo](https://ergo.services) | 3.3.0, module version v1.999.330 |
| [Hollywood](https://github.com/anthdm/hollywood) | v1.0.5 |
| [GoAkt](https://github.com/tochemey/goakt) | v4.5.6 |
| [Proto.Actor](https://github.com/asynkron/protoactor-go) | its development branch at 288962e, since it has no release tags |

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
two runs once it skips the lines that tell them apart:

```sh
go run golang.org/x/perf/cmd/benchstat@latest -ignore date,suite,cpu,goos,goarch results.txt new.txt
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
