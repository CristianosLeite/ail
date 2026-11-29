# TODO

This file records current limits and the work needed to lift them. Favor
changes that reduce the token cost of real AIL programs. Keep the compiler's
fixed point and use in its source only what the pinned seed understands.
See the [roadmap](roadmap.md) for project history.

An item is a checkbox under the section of its subject. When it is
completed it is moved to [BACKLOG.md](BACKLOG.md), which has every item
that was done, under the same section.

## Packages and the `ail` command

AIL and what is built on it (ail-bench, ail-extensions, aildb) are to
share one way to say what a project is called, which version it is and
what it needs, as `Cargo.toml` is for Rust, and one command that makes a
project, adds and removes its dependencies, builds, runs and tests it, as
simple as cargo and npm (user, 2026-11-22). Decided with it: a manifest of
lines of a key and its values; a semantic version of AIL apart from the
number of the seed; a dependency is a git repository and a version, the
tag `v<version>`, with a lock file that has the revision; one installed
toolchain, the command, the compiler and the library.

- [ ] The repository ail-bench moved to `Ailfile`. ail-extensions is a
  package since its pull request 2 (2026-11-22), and aildb since the
  packages.
- [ ] Left for later: several installed toolchains, a registry of
  packages.

## Text formats and the network

`lib/std/num.aiw`, `lib/std/json.aiw`, `lib/net/http.aiw` and
`lib/net/httpd.aiw` are written, and the version 0.1.1 of AIL is the
first that has them ([BACKLOG.md](BACKLOG.md)).

- [ ] A double written as the shortest decimal that names it, for the
  writer of JSON.
- [ ] Left for later: a connection that is kept, TLS and names for the
  client; the server measured under many connections.

A proof of concept of 2026-11-29 was a service that answers a search
for nearest neighbours over HTTP, two processes behind a balancer that
passes them its connections, at 1,200 requests a second on one
processor. It was written with `sys` throughout, 400 lines, since the
library did not serve it; its sources were not kept. The items below
and the two marked with that date under Runtime are what it lacked.
Nothing of them was asked for by the user yet.

- [ ] A connection that is kept in `lib/net/httpd.aiw`: the server
  writes `Connection: close` and closes after each response, and a
  client that sends its requests over a few connections, as a
  balancer and a load test do, cannot be served by it. This was why
  the proof of concept had a server of its own.
- [ ] A wait of the poller with a limit, as an option that is off
  unless asked for: the thread that sleeps in `epoll_wait` with no
  limit lets its processor go idle, and the first request after that
  pays for waking it. With a wait of 60 microseconds (`epoll_pwait2`)
  the 99th percentile of a response went from 0.395 ms to 0.310 ms,
  for 1.8 percent of a processor while nothing arrives. Measured on
  the loop of the proof of concept, not on `asyncpoll`, which is to be
  measured before anything is changed.
- [ ] An example of such a server in `examples/` or in ail-bench,
  which times nothing over a network. The user's to decide: nothing
  of the proof of concept was to be published.

## Runtime

[RUNTIME.md](RUNTIME.md) moves what a program asks of its platform behind
a runtime, so that AIL runs on more than x86-64 Linux, at the speed of C
with the calls of the runtime counted. Decided with it (user,
2026-11-26): the runtime is part of each executable, put there by the
compiler, with no linker and no object file; it is written in C first,
built by `cc` in `make`, and then in AIL; one pull request when all of
it is done, and the version 0.2.0 after it. The first two phases are
done for x86-64 Linux ([BACKLOG.md](BACKLOG.md)): the runtime is AIL
source that the compiler compiles with every program
([runtime.md](runtime.md)), and the version 0.2.0 is that state, with
the runtime of Windows as far as Wine shows it. The seed 8 is
published; the seed 7, which had the runtime in C, is not.

- [ ] What else a linker of Microsoft writes into an executable and
  the compiler for Windows does not: a time of linking, a sum of the
  file and a resource with its version. Microsoft Defender takes a
  program of the tests for malware now and then
  ([runtime.md](runtime.md)), and what the documents of Microsoft
  offer a developer is to submit the file that was taken and to sign
  what is released; nothing is to be tuned until a scan passes.
- [ ] A second platform, and a third (user, 2026-11-26). First Windows
  on x86-64, run under Wine: the same instructions, another form of
  executable, another convention for calls, and no system calls, so
  that every service is the runtime's. Then Linux on aarch64, a second
  set of instructions, run under an emulator that is to be installed.
  For each: the compiler with a target, its runtime in `rt/`, a small
  program, then the test suite. Windows is done as far as Wine shows
  ([BACKLOG.md](BACKLOG.md)): its compiler, its fixed point, every
  service, 579 tests, and on Windows 11 itself, where `tests/win.sh`
  passed with 607 tests on 2026-11-27 ([BACKLOG.md](BACKLOG.md)). Left
  there: what the tests of faults are to expect, the six services of
  2026-11-27 and the five of 2026-11-28 under Wine, and the command
  `ail`, which builds and tests a package for Windows from Linux
  since 2026-11-28 (`--target`, [cli.md](cli.md)) and runs on
  Windows itself since the same day ([BACKLOG.md](BACKLOG.md)); its
  tests there are one check of `tests/win.sh`, where `tests/cli.sh`
  has hundreds for Linux, and its dependencies from git were not
  tried on Windows. Linux on aarch64
  is to do. Its tools need no installation by root: `apt-get download
  qemu-user binutils-aarch64-linux-gnu` and `dpkg -x` into a directory
  give `qemu-aarch64` and `aarch64-linux-gnu-as`, which ran a program
  written by hand (2026-11-26). The work is a second code generator:
  the rows of the statement table, the encoders of `compiler/emit.aiw`
  and the instruction selection of `compiler/expr.aiw` are x86-64
  throughout, jumps and calls are four bytes of distance where aarch64
  has fields of an instruction word, and its system calls are others
  (no `open`, `fork` or `poll`). It starts with the split of the
  compiler into shared and target files, the x86-64 output unchanged
  by a byte, and a first backend may compile every statement by its
  row, as lines with a string are compiled now, before it selects
  instructions.
- [ ] The gaps to C closed, each change measured first. Known: every
  executable has all of the runtime, 17.8 KiB, where it could have the
  functions it reaches; a service compiled in place moves its values
  through the variables of its function; a division by a constant is a
  division where C multiplies (`allocs` lost 13% to that before its
  sizes were a mask).
- [ ] The tests that take an error for a descriptor: `(fd>2)` is true
  of an error, since a comparison knows no sign, and in places it is
  the only word of a test on an open (a review of `99c2a6a`, user,
  2026-11-28, which asked for them to be looked through apart from
  `tests/win/private.aiw`, where every descriptor is bounded now).
- [ ] Services the proof of concept of 2026-11-29 asked the kernel
  for by number, which a program for Windows cannot: a file mapped
  into memory (`lseek` and `mmap`; aildb maps its snapshots the same
  way), a socket of the Unix domain that listens and one that
  connects, a descriptor passed to another process (`sendmsg` and
  `recvmsg` with `SCM_RIGHTS`), and an option of a socket
  (`setsockopt`, for `TCP_NODELAY` and `SO_REUSEADDR`). The mapping is
  the first, since two projects need it.
- [ ] The names `epoll_create1`, `epoll_ctl`, `epoll_wait`,
  `epoll_pwait2`, `accept4`, `sendmsg`, `recvmsg` and `setsockopt` in
  `sysnames`, which a source writes as 291, 233, 232, 441, 288, 46, 47
  and 54 now (2026-11-29). Each goes into the list of
  `tests/tables.sh` and the table of `docs/language.md`.

## Statements on several integers

- [ ] A sum of squared differences of integers of 16 bits, as `fdot4`
  is for binary32, or statements on several integers at an address as
  `padd` and `pmadd` are for doubles (2026-11-29). The search of the
  proof of concept compared one coordinate after the other, where the
  programs it was measured against use AVX2, and its 99th percentile
  stayed 10 percent above the best of them (0.310 against 0.280 ms).
  That the difference is the search is a guess: the time of the
  search alone is to be measured against a C program first.

## Messages of the compiler

- [ ] `duplicate name` for a variable of the top level that has the
  name of a `data` or a `buf` declared later says the name and the
  line of the second alone (2026-11-29). The line of the first would
  say what to rename.
