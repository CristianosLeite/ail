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

- [ ] Left for later: TLS and names for the client; the server and a
  client that keeps its connection measured under many connections.

A proof of concept of 2026-11-29 was a service that answers a search
for nearest neighbours over HTTP, two processes behind a balancer that
passes them its connections, at 1,200 requests a second on one
processor. It was written with `sys` throughout, 400 lines, since the
library did not serve it; its sources were not kept. The item below
and those marked with that date under Runtime and under the
statements on several integers are what is left of what it lacked.
The user asked for the connection that is kept, by the server and
then by the client, and for the services (2026-11-29), and then for
what was left open, the wait of the poller with a limit among it
(2026-11-30, [BACKLOG.md](BACKLOG.md)).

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
  passed with 607 tests on 2026-11-27 ([BACKLOG.md](BACKLOG.md)), and
  under Wine 10.0 with every service on 2026-11-29. Left there: what
  the tests of faults are to expect, and the command `ail`, which builds and tests a package for Windows from Linux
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
  through the variables of its function. A division by a number that
  is written is a multiplication since 2026-11-30
  ([BACKLOG.md](BACKLOG.md)); a signed one (`sdiv`, `smod`) and one
  in a line that has a string are divisions still.
- [ ] What the services of 2026-11-29 left (`sockopt`, `listenu`,
  `connectu`, `sendfd`, `recvfd`, [BACKLOG.md](BACKLOG.md)): a
  descriptor passed to another process is of Linux alone, and what
  Windows has for it (`WSADuplicateSocket`, `DuplicateHandle`) wants
  the number of the other process.

## Statements on several integers

- [ ] `ssd2` against a C program, and with AVX2 (2026-11-30). The
  statement ([BACKLOG.md](BACKLOG.md)) takes eight integers a round
  with SSE2 and was timed against a loop in AIL alone, 3.5 to 4 times
  as fast; the programs the proof of concept was measured against
  take sixteen with AVX2. The search of the proof of concept is to be
  timed with it, against a C program, before more is written: that
  its 99th percentile (0.310 against 0.280 ms) is the search is still
  a guess. Statements on several integers at an address, as `padd`
  is for doubles, wait for a program that needs a result that is a
  run of integers.
- [ ] The least squared distance from a point to a box, of integers
  of 16 bits (2026-11-30): one number for a point `q` and the two
  corners `l` and `h` of a box, the sum over `n` elements of the
  square of `l-q` where `q` is below `l` and of `q-h` where it is
  above `h`, on the model of `ssd2`. It is the bound by which a
  search for nearest neighbours leaves a node of a tree or a cluster
  unread. A proof of concept of that day, in the session of aildb and
  not kept, searched 3,000,000 vectors of 14 dimensions for the five
  nearest through 16,384 clusters under a binary tree of boxes: the
  bound was a loop of `load2`, comparisons and a multiplication, some
  29 nanoseconds a box where `ssd2` took 3.4 a vector of 16, and the
  bounds were 14.8 of the 37 microseconds of a search at the median,
  more than the 6.6 of the vectors read (Core i7-12700H, one
  processor, the 50,000 requests of the test of Rinha de Backend
  2026). The same loop without a jump, `(q<l)*(l-q)+(q>h)*(q-h)`,
  took as long. With SSE2 it is `psubusw` both ways for values
  without a sign, an `por` and the squares of `ssd2`. To be measured
  before it is written, as `ssd2` was.
- [ ] `ssd2` with AVX2, sixteen elements a round, where the processor
  has it (2026-11-30; the first item has the timing against C that is
  owed first). In the same proof of concept the vectors read were the
  larger part of a search at the 99th percentile, 78 of 163
  microseconds, 21,000 to 35,000 vectors a search. A program compiled
  for every x86-64 has SSE2 alone, so this asks how a program says
  that it may use more, or asks the processor when it starts: not
  decided.
