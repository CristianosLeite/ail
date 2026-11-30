# The runtime

A program asks its platform for a few things: to start and to end, for
memory, for the bytes of a file, for a thread, a socket, another
program. The runtime is the code that does them, behind names that are
the same on every platform. The compiler compiles it into each
executable and the statement [`rt`](language.md#rt) calls it; `alloc`,
`free`, `args` and the end of a program are calls of it too.
[RUNTIME.md](RUNTIME.md) is the plan this follows. What a program wants
of x86-64 Linux alone it still asks with [`sys`](language.md#sys).

There is one runtime now, for x86-64 Linux, written in AIL:
`rt/linux-x86_64/rt.aiw`. It was written in C first, compiled without a
C library into an image that stood in every executable; the two were
run against the same tests, service by service, before the C one was
removed (2026-11-26).

## Services

A service takes up to five values and gives up to two results. An error
is a negative number larger than -4096, one of those below; any other
result is a value.

| Number | Service | Values | Results |
|---|---|---|---|
| 1 | `exit` | status | none: the process ends, with every thread |
| 2 | `args` | | the address of the number of arguments; behind it the address of each argument, a zero, the address of each string of the environment, a zero. Each ends with a NUL |
| 3 | `alloc` | size | the address of that many bytes of zeros, a multiple of 16, or 0. Threads that `thread` started may call it and `free` at the same time |
| 4 | `free` | address | none. The address is one `alloc` gave, or 0, which does nothing |
| 5 | `open` | address and length of a path, flags, mode | a descriptor, or an error |
| 6 | `close` | descriptor | 0, or an error |
| 7 | `read` | descriptor, address, size | the bytes read, at most the size and 0 at the end, or an error |
| 8 | `write` | descriptor, address, size | the bytes written, at most the size, or an error |
| 9 | `pipeerr` | | 0, or an error. From now on a `write` to a pipe or a socket whose other end is closed gives the error -32; until it is called such a write ends the process on Linux. It holds for the programs the process starts too |
| 10 | `mkdir` | address and length of a path, mode | 0, or an error (-17 if it is there) |
| 11 | `unlink` | address and length of a path | 0, or an error: the file is removed |
| 12 | `rmdir` | address and length of a path | 0, or an error (-39 if it is not empty): the empty directory is removed |
| 13 | `rename` | address and length of a path, and of another | 0, or an error: the file has the second path, in place of a file that had it |
| 14 | `names` | descriptor of a directory, address, size | the bytes written, 0 after the last name, or an error (-22 for a size below 512): the next names of the directory, each with a NUL behind it, none of them `.` or `..` |
| 15 | `clock` |  | nanoseconds of the clock that only goes forward, since a moment that is the same for the whole run |
| 16 | `sleep` | nanoseconds | 0, or the error -4 of a wait that ended early |
| 17 | `wait` | address, value, nanoseconds or -1 | 0 after a `wake` of the address, -11 if the four bytes there were not the value, -110 after the time, -4 after a signal: the thread sleeps while the four bytes at the address are the value, and looks again whatever comes back |
| 18 | `wake` | address, number | how many threads that sleep in a `wait` of the address were woken, at most the number |
| 19 | `cpus` |  | the processors the process may run on, at least 1 |
| 20 | `thread` | address of a function, value | 0, or an error: a thread calls the function with the value and ends when it returns. Its stack is 8 MiB with a closed page under it, so a function that needs more faults |
| 21 | `poller` |  | a poller, which tells which of the descriptors it watches may be read or written without waiting, or an error. It is closed with `close` |
| 22 | `watch` | poller, descriptor, 1 to read, 2 to write or 3, tag | 0, or an error; -1 for a descriptor that is always ready, a plain file. The descriptor no longer waits from then on: a `read` or `write` that cannot go on gives -11, and the poller says once when it can |
| 23 | `unwatch` | poller, descriptor | 0, or an error |
| 24 | `poll` | poller, address, most events (up to 64), milliseconds or -1 | the number of events written at the address, 16 bytes each: 1 for may be read, 2 for may be written or 3, an error or a closed end counting as both, and the tag of the descriptor. 0 after the time, or an error |
| 25 | `waker` |  | a descriptor that a poller watches to read and that `wakeup` makes ready from any thread, or an error |
| 26 | `wakeup` | waker | 8, or an error |
| 27 | `listen` | IPv4 address as a number (0 for every address), port (0 for any), most connections that wait | a socket that listens and does not wait, or an error |
| 28 | `accept` | socket that listens | the next connection, a socket that does not wait; -11 if there is none now |
| 29 | `socket` |  | a socket for a stream that does not wait, or an error |
| 30 | `connect` | socket, IPv4 address, port | 0, or -115 while it goes on: the socket may be written when it is done and `sockerr` says how it ended |
| 31 | `sockerr` | socket | 0, or the error the socket has to report |
| 32 | `port` | socket | its port, or an error |
| 33 | `send` | socket, address, size | the bytes written, or an error: -32 if the other end is closed, -88 for a descriptor that is no socket |
| 34 | `writeq` | descriptor, address, size | the bytes written, or an error: a `write` that gives -32 for a pipe nobody reads without ending the process, whether `pipeerr` was called or not |
| 35 | `start` | address of the arguments, address of an environment or 0 for that of the process, address of three descriptors, flags | the number of a child process, or an error. The arguments and the environment are addresses of strings that end with a NUL, with a 0 after the last; the first argument is the program, a path if it has a slash and else a name looked for in the directories of `PATH`. The three descriptors, 8 bytes each, become its 0, 1 and 2, -1 for the one of the process; one that is given stays open in the child however it was opened. With the flag 1 the child is killed when the thread that started it ends. With the flag 2 it leads a group of processes of its own, which the programs it starts are in unless they leave it: the group is killed when `reap` has taken the child, whatever the child left running, and when the process that started it ends, however that ends. A program that cannot be started is a child that ends with 127 |
| 36 | `reap` | child, milliseconds or 0 for no limit | its exit status, 0 to 255; the signal that ended it, negated; -1000 if it still ran after the time, and was killed; -1001 if there is no such child; the error of the platform if it refuses to end a child whose time is over, which is then left as it is and may be given to `reap` again, unless it has ended meanwhile, which gives what it ended with. Only a child of the process is waited for and killed, never another process that has the number: a number that is not 1 to 2^31-1 is no child, and a child that one thread waits for is no child to another thread meanwhile, so that no `reap` takes it and frees its number during the wait. On Linux that holds against anything that takes children when the wait has a descriptor of the child, as it has on every kernel since 5.4 unless the process is out of descriptors; without one it holds against `reap` alone, so a program that takes children with `sys` must not do so during a `reap` with a time, and where the kernel itself takes the children that end (the process ignores `SIGCHLD`, or set `SA_NOCLDWAIT`), or does not say whether it does (a filter that refuses `rt_sigaction`), a child whose time is over is sent no signal: the error that kept the descriptor away is the result and the child is left. What the process does with `SIGCHLD` is asked once, when the time is over, so a program must not change it during such a `reap` either. The time is all 64 bits |
| 37 | `pin` | processor | the processor the thread and the programs it starts are bound to from now on, that one or the lowest it may run on, or an error |
| 38 | `cwd` | address, size | the length of the path of the directory of the process, which is written there with a NUL behind it that is not counted, or an error: -34 if it does not fit |
| 39 | `chdir` | path | 0, or an error: the directory at the path is the one of the process from now on, for every thread |
| 40 | `real` | path, address, size | the length of the path of the directory as the system names it, from the root and with no link and no `..` in it, written as `cwd` writes one, or an error. On Linux it is what the link of a descriptor of the directory in `/proc/self/fd` leads to, so a directory that may be entered and not listed has a name too, one that cannot be entered is an error, as is one that was removed, -2, and the process stays in the directory it is in |
| 41 | `self` | address, size | the length of the path of the executable of the process, which is written there, or an error: -36 if it does not fit |
| 42 | `kind` | path | 1 for a file, 2 for a directory, 3 for a link, which is not followed, 4 for anything else, or an error: -2 if nothing is there |
| 43 | `chmod` | descriptor, mode | 0, or an error: the open file has the mode, whatever the process leaves out of the mode of a file it makes |
| 44 | `pid` |  | a number that no other process has while this one runs |
| 45 | `lock` | path | a descriptor that holds the lock of the directory or file at the path until it is closed or the process ends, or an error, -22 for what is neither a directory nor a plain file. One process at a time has the lock, and the service waits for the one that has it; a program that is started does not get the descriptor, and a process that has the lock must not ask for it again |
| 46 | `become` | address of the arguments, address of an environment or 0 for that of the process | only an error, if the program cannot be started, -2 if it is not there and -8 if the file is no program: else the program is there in place of the process, with its descriptors but for those opened to be closed then, and nothing of the process goes on. The arguments and the environment are those of `start`, and the program is found as there |
| 47 | `seek` | descriptor, bytes, 0 from the start of the file, 1 from the place it is at or 2 from its end | the place in the file that its next `read` or `write` is at, counted from the start, or an error: -22 for another third value or a place before the start, -29 for a pipe or a socket |
| 48 | `pwrite` | descriptor, address, size, place | the bytes written at that place of the file, at most the size, or an error, -22 for a place before the start and -9 for a descriptor that was not opened to write or was opened to write at the end of the file (1024 of the flags of `open`), which no place is given to; the place of `seek` stays what it was, also while other threads read and write the descriptor |
| 49 | `truncate` | descriptor, length | 0, or an error: the file is that many bytes long, the new ones zeros |
| 50 | `sync` | descriptor | 0, or an error: what was written to the file is on its device, or, for a directory, the names in it |
| 51 | `stat` | address and length of a path, address | 0, or an error, -2 if nothing is there: four numbers of 8 bytes at the address, for what is at the path, a link not followed: its kind as `kind` gives it, the size of a file in bytes, and the nanoseconds since 1970 at which its bytes last changed and at which anything of it did |
| 52 | `fstat` | descriptor, address | the same for what the descriptor is open on |
| 53 | `time` |  | nanoseconds since 1970 by the clock of the system, the time of day: it may be set, and so go back, where `clock` only goes forward, or an error if the system does not say it |
| 54 | `random` | address, size | the size, or an error: that many bytes at the address that nobody can guess, from the generator of the system |
| 55 | `platform` |  | the platform the program was compiled for: 1 for x86-64 Linux, 2 for x86-64 Windows |
| 56 | `trylock` | path | the descriptor that `lock` gives, or an error: the lock is not waited for, and -11 says that a process has it, this one too |
| 57 | `map` | descriptor, size | the address of memory that is the first bytes of the file, that many, to be read and not written, or an error: -22 for no bytes and for more than the file has. What is written to the file afterwards is read there too on Linux, and is not to be counted on elsewhere (Windows, below). The memory stays when the descriptor is closed, and when the file is removed or another file gets its name, of which it then has nothing; a file must not be cut while it is mapped |
| 58 | `unmap` | address, size | 0, or an error: the memory that `map` gave for that size is given back |
| 59 | `anon` | | a descriptor of a file that has no name, to read and to write, empty and at its start, or an error. It is there until it is closed by every process that has it, and a program the process starts has it only as one of the three descriptors `start` is given |
| 60 | `kill` | child | 0, or an error, -1001 if there is no such child: the child, one that `start` gave and `reap` has not taken, is ended at once, whatever it does. It is still to be taken, and `reap` then gives -9 for it, or what it ended with if it had ended before. The programs it started go on, unless it leads a group (the flag 2 of `start`), which ends when `reap` has taken it |
| 61 | `openat` | descriptor of a directory, address and length of a name, flags, mode | a descriptor of what has the name in that directory, or an error. The name is one name: -22 for none, for `.` and `..` and for one with a `/` in it. A link at the name is not followed, and is the error -40. The flags are those of `open`; 64 with 0x10000 makes the directory if it is not there, with the mode, and opens it. With 0x200000 the thing is opened only to be asked what it is, by `fstat` and `fdpath`, and a directory to be the one of another `openat`, whether 0x10000 was asked with it or not: nothing of it is read or written and its names are not read (-9), a pipe or a device is not opened, and a link is then no error and is opened as itself, of the kind 3, unless a directory was asked for. A directory is made with 64 and 0x10000 then too; a file is not made. With 0x800000 a file keeps its name where the system can hold one: for as long as the descriptor is open no process removes the file or gives it another name on Windows, where the open is refused, -13, while a process has the file open to remove it; on Linux the flag does nothing, and a file that is open may lose its name. With 0x1000000 what the call makes, a file with 64 or a directory with 64 and 0x10000, is the user's alone: on Linux by its mode, which the caller gives without a bit for others (384 for a file, 448 for a directory), and on Windows by its rights, the user of the process and nobody else, with nothing taken over from the directory it is made in; what the call opens with the flag, made by it or there already, must be the user's alone to change, or it is the error -1 and a file is not cut: on Linux its owner is the user the process acts as or root and its mode has no bit to write for the group or the others (0022), on Windows its owner is the user, the system or the administrators and no entry of its rights lets anybody else write it, add to it, remove it or what is in it, or change its rights. That others may read it is no error |
| 62 | `fdpath` | descriptor, address, size | the length of the path that the system has for what the descriptor is open on, from the root and with no link in it, written there as `cwd` writes one, or an error: -34 if it does not fit, -22 for what has no path, a pipe or a socket, and -2 for a file that the path does not lead to any more: one that has no name left, or whose name there was removed while it has another |
| 63 | `lockfd` | descriptor | 0, or an error: the lock that `lock` takes of a file, taken for the file the descriptor is open on, which is held until the descriptor is closed or the process ends. It is not waited for: -11 says that a process has it, by `lock`, `trylock` or `lockfd`, this one too by another descriptor. -22 for what is no plain file. The descriptor is one opened to read or to write, and one that has the lock does not ask again |
| 64 | `access` | address and length of a path, 1 to run or 4 to read | 0 if the process may do that with what is at the path, a link followed, or an error: -13 if it may not, -2 if nothing is there, -22 for another number. A directory that may be entered may be run. It says what is so when it is asked: a program that goes on to start or to open the file takes the answer of that too |
| 65 | `temp` | | a descriptor of a new file with a name of its own, to read and to write, empty, or an error. It is in the directory of the system for temporary files, is made by this call and is never a file that was there, and stays until it is removed (`unlink`); `fdpath` gives its path. A program the process starts has it only as one of the three descriptors `start` is given, or opens it by that path |
| 66 | `sockopt` | socket, the option, a number | 0, or an error: an option of the socket is set. The option 1 is that what is written goes out at once and is not held back to go with what is written next (`TCP_NODELAY`), on for a number that is not 0 and off for 0; -22 for another option, -88 for a descriptor that is no socket |
| 67 | `listenu` | address and length of a path, most connections that wait | a socket of the Unix domain that listens at the path and does not wait, for `accept`, or an error. It makes the path, which must not be there (-98) and stays when the socket is closed: a program removes it with `unlink`, before it listens and when it is done. -36 for a path above 107 bytes, -22 for an empty one |
| 68 | `connectu` | address and length of a path | a socket for a stream, connected to the one that listens at the path, that does not wait, or an error: -2 if nothing is at the path, -111 if nobody listens there, -11 if too many wait to be accepted; -36 and -22 as for `listenu`. It is read, written (`send`), watched and closed like a socket that `connect` connected |
| 69 | `sendfd` | Unix-domain stream or datagram socket, descriptor | 0, or an error: the descriptor is passed to the process at the other end of the socket, which takes it with `recvfd`; it stays open here. With it goes one byte that `recvfd` takes. -11 if the socket takes nothing now, -9 for a descriptor that is none, -88 for one that is no socket, -32 if the other end is closed, -95 for a socket of another domain (TCP, UDP) or type. Linux alone |
| 70 | `recvfd` | Unix-domain stream or datagram socket | a descriptor that the other end passed with `sendfd`, or an error. It is a descriptor of this process for the same open file, socket or pipe: the place in a file and whether it waits are shared with the one that was sent, and a program that `start` starts does not get it unless it is given. -11 if there is none now, -32 if the other end is closed, -71 for bytes that came without a descriptor, of which one is taken, for an empty datagram, and for a message with more than one descriptor, which are closed, as is, whatever the message, the descriptor of the process that sent, which the kernel adds for a socket that asked for it (`SO_PASSPIDFD`). A socket of another domain or type returns -95 before any message is read. Linux alone |
| 71 | `pollns` | poller, address, most events (up to 64), nanoseconds or -1 | as `poll`, with the time in nanoseconds: a wait shorter than a millisecond. Linux before 5.11 and Windows wait the whole milliseconds that hold the time, more than 2^31-1 of them in several waits |

The descriptors 0, 1 and 2 are the input, the output and the error
output the process was started with. A path is its bytes, at most 4095,
with no NUL behind them. The flags of `open` are a sum of 0 to read, 1 to
write or 2 for both, 64 to make the file if it is not there (with the
mode, the bits of its permissions), 512 to cut it to no bytes, 1024 to
write at its end, 0x10000 for a directory, whose names `names` gives,
and 0x80000 to close it in a program the process starts. `read` and `write` may do less than they were asked, and a
caller that wants all asks again.

On Linux `open` takes 0x200000 too (`O_PATH` of the kernel), and it is
of Linux alone there: the runtime of Windows does not look at it in
`open` and opens the thing as without it, so a program for both adds
the flag where `platform` says Linux, or opens below a directory with
`openat`, which has the flag on both. What is at the path is opened
only to be asked what it is: `fstat` and `fdpath` take the descriptor,
and a directory opened so, with 0x10000 or without, is the directory
of an `openat`. The process needs no right to read what it opens so,
only to enter the directories of the path: a directory that may be
entered and not read is opened. Nothing of it is read or written and
its names are not read (-9), and 64 makes no file with it. It is not
`openat` with a path: `open` takes a whole path and follows the links
in it and at its end, where `openat` takes one name and follows none.
The test is `rt_open_look`, which Linux alone runs.

The errors that a caller may tell apart, with the numbers Linux gives
them; a runtime for another platform gives the same numbers:

| Number | Meaning |
|---|---|
| -2 | no such file |
| -4 | interrupted: ask again |
| -9 | no such descriptor |
| -11 | nothing now, for a descriptor that does not wait |
| -12 | no memory |
| -13 | not allowed |
| -17 | the file is there |
| -28 | no room left |
| -32 | the other end is closed |
| -22 | a value that the service does not take |
| -36 | the path is too long |
| -88 | not a socket |
| -98 | the port is taken |
| -104 | the other end broke the connection |
| -110 | the time is over |
| -111 | nobody listens there |
| -115 | it goes on |
| -39 | the directory is not empty |
| -40 | a link where none is followed |
| -20 | not a directory |
| -21 | a directory |

## Memory on Linux

A block has 16 bytes before its address, which say what it is. Up to 32
KiB with those 16 it is one of 39 sizes, four for each doubling above 128
bytes, cut from chunks of 256 KiB that are mapped as they are needed and
never given back. `free` puts such a block first in the list of its size,
and `alloc` takes the first of the list, clears it, and only cuts a new
block when the list is empty; what is cut from a chunk is zeros already.
A larger block is a mapping of its own, which `free` gives back to the
kernel. The lists are in the state and are locked, by a few instructions
that spin, only once `thread` has started a thread. On the program
`allocs` of ail-bench, 200000 blocks of 16 to 1039 bytes with 64 alive,
this takes 0.99 of the time of `calloc` and `free` of the C library; a
mapping for every block took 79 times as long.

## How the runtime is part of a program

`rt/linux-x86_64/rt.aiw` is AIL source that the compiler has as data
(`build/rt/linux-x86_64/source.aiw`, written by `rt/source.sh` without its comments)
and compiles in front of every program, as if the program began with
it. A function `rt_<name>` there is the service `name`: it takes the
values of the service and returns its results, and a statement that
calls the service is a call of that function, with all that a call has:
values in `rax`, `rdi`, `rsi`, `rdx` and `r10`, results in `rax` and
`rdi`, the registers of the variables kept. In a function, a short
service is compiled in place of its call, so `rt write` in a function
is the system call and nothing around it.

`state.aiw` is compiled behind the program and declares what the
runtime keeps, the buffer `rt_state`, so that its bytes are behind the
buffers of the program. The table `rtnames` of the compiler says for
each service whether it has anything there; a program that calls no
such service has no bytes of state, and one that keeps nothing in
memory has no writable segment. Behind `rt_state` it declares
`rt_wide`, 8 bytes that no service reads: the code of a statement with
a wide form, `ssd2` and `box2`, keeps in the first whether the
processor has AVX2 (0 not asked yet, 1 no, 2 yes;
[compiler.md](compiler.md#wide-forms)), and a program with such a
statement has the state as one that calls a service has.

The first line of `rt.aiw` is the first that a process runs: `stack
rt_state` keeps the stack the process starts with, which is what
`args` gives. In a program that calls no service that reads it, the
compiler makes the line do nothing. The second line jumps past every
function of the runtime to the program, so a process touches the first
page of that code and the pages of what it calls.

Every name of the two files starts with `rt_`, variables and labels too,
and a program has no name that does: a function of the runtime that is
compiled in place is read where the program's names are known, and `as`
on the name of a `var` of the program would write that `var`.

The statement `stack p` is for that first line: it stores the stack
pointer at the address `p`, and is allowed at top level only.

An executable with the runtime is 17.8 KiB longer than without, all of
its functions being in each (11.7 KiB before the services of 2026-11-26
for the command `ail`, which are 6.1 KiB of it; `hello` with them
against `hello` without, 3000 starts each in turn on one CPU, took
50.0 against 49.7 microseconds in the median, and 49.5 against 49.3
the other way round). A program starts in the time it took
before there was a runtime, within half a microsecond of 48: started in
turn 3000 times each on one CPU, `hello` took 48.2 and 48.4
microseconds in the median against 47.9 for the one of the revision
before the runtime (the C runtime cost two microseconds). On the
programs of ail-bench that spend their time in the runtime it takes
0.85 (`iocopy`), 0.98 (`iosmall`) and 0.99 (`allocs`) of the time of the
C programs with the C library.

## A new service

A function `rt_<name>` in `rt/linux-x86_64/rt.aiw` and in the file of
every other platform, since the compiler of each wants one for every
row, a row in the table
`rtnames` of `compiler/tables.aiw` with a number of its own, its values,
its results and what it needs of the state, a line in the tables here
and in [language.md](language.md#rt), and tests `tests/rt_*`. The
source of the compiler may call it once a seed that has it is pinned.

## Windows on x86-64

The second platform, to see whether the services can be had where
nothing is as on Linux: `rt/windows-x86_64/rt.aiw`, and a compiler for
it, `build/ailc-windows-x86_64`, which runs on Linux and writes
executables of Windows (`make build/ailc-windows-x86_64`; `make
build/windows-x86_64/hello.exe` for an example). They are run under
Wine, by `tests/win.sh`.

Windows has no system calls for a program to make. Every service calls
functions of its libraries, whose addresses the loader writes into the
import tables of the executable; `compiler/windows-x86_64/imports.list`
names them, and `imports.sh` makes the tables of that list and tells
the runtime where each address is, as a `const` in front of its source.
A service puts the values of such a function into a `local` and calls
it with [`ccall`](language.md#ccall-and-base), which passes them as
Windows wants them, at the place that [`base`](language.md#ccall-and-base)
and the `const` give.

What differs behind the same services: a descriptor is a number of the
runtime, which keeps the handle of Windows for each of 256 in its
state, 0, 1 and 2 being the input and the outputs it asks Windows for
when they are first used; `args` cuts the one line that Windows has for
the arguments, as its C library does, at its first call; memory comes
from `VirtualAlloc`, in the same blocks; an error of Windows becomes
the number of this page. The statement `sys` is no statement there.

Windows loads an executable where it chooses, at another address for
each file and each start of the system, as it loads what a linker of
Microsoft writes (`DYNAMICBASE` and `HIGHENTROPYVA` in the header): no
instruction of a program has an address in it, so there is nothing
for Windows to change in the image, and the header has no table of
relocations and does not say that one was taken out. Windows 11
(build 26300) loaded a program at 0x7ff6a1140000 and a copy of its
file at 0x7ff768bd0000 on 2026-11-28, where both were at 0x140000000
before. Wine and a Windows before 8 may load it at the address the
header names, which changes nothing for the program.

The runtime has every service. The compiler compiled for Windows runs
under Wine and compiles its own source to the file it is. Windows loads
no image above 0x77000000 bytes, the buffers of a program included,
whatever the address it is loaded at, so the compiler for Windows
reports `buffers too big` for a program whose image would be larger.
Wine loads any, so `tests/win.sh` reads the size of the image of the
compiler in its header, and that of a program whose buffers end at
that size. Of the tests
that have no `sys`, 579 give their output and status there, the tasks,
the async library with its sockets and the HTTP client and server among
them; 21 are of Linux alone and say why in `tests/win.skip`.

Microsoft Defender takes a program for malware now and then, by its
model and not by a signature: in November 2026 two of the 628 programs
of the tests, `tests/win/stale.aiw` and `tests/rt_open_threads.aiw`
(`Sabsik`, `Wacatac`). The first of them it did not let start; the
same source compiled after the runtime had got one more import
started, and so did the second. Nothing in the
header decides it: one byte changed there, a time of linking for one,
clears a program or does not, by the value of the byte. That is what
one scan recorded, and no rule of what Defender takes. A file it takes
wrongly is submitted to Microsoft, the very file that was flagged
(https://www.microsoft.com/en-us/wdsi/filesubmission). A signature
does not answer the verdict: it says who published a file and that it
is unchanged, and a signed file is taken too; and a directory left out
of the scan is one Defender no longer looks at.

Where a service cannot be on Windows what it is on Linux:

- A directory is opened for its names and for what is known of it.
  `names` is a search of the path it was opened by, so it gives the
  names of whatever that path leads to when it is first asked; `fstat`
  asks a handle that is on the directory since it was opened, whatever
  its path leads to later. While the descriptor is open Windows may
  keep the name of a directory that was removed. Names are in the code
  page of the process, not UTF-8.
- A path is too long, -36, from 260 bytes on, counted with the
  directory the process is in, and not from 4096. Windows says of such
  a path that it is not there, so after that answer the runtime asks
  `GetFullPathNameA`, which says that it is too long.
- `wake` does not say how many threads it woke, and gives 0. `wait`
  returns 0 also when the bytes changed while it slept.
- A thread is one of Windows, with a stack that Windows keeps; a
  function that needs more than its 8 MiB ends the process.
- `start` gives the number 1 for a program that cannot be started, and
  `reap` takes it as a child that ended with 127, since there is no
  child to end so, and so is one given a descriptor that is not an open
  file. The program is found by a path with either slash. The child
  gets copies of the three handles, made for it and closed once it is
  started, and a list that names them: it inherits those and no other
  handle of the process. A child that is held ends when the process
  that started it ends, not the thread: it is in a job of Windows from
  the moment it is made, by the same list (Windows 10), and is not
  started where Windows gives no such job. `reap` gives a fault of the child as the signal Linux has
  for it, negated: -11, -8, -4, or -6 for any other.
  A child is a handle there, which is closed when the child is taken
  and which Windows then gives to a later child, so the program never
  has it: `start` gives a number of the runtime, from 2 on, that no
  other child of the process gets, and the runtime keeps a list of the
  children that are not yet taken, each with its number and its
  handle. One `reap` at a time has a child, as on Linux, and a number
  that is not in the list is no child, -1001: the number of a child
  that was taken stays that whatever is started afterwards.
- `clock` is the counter of Windows; `sleep` waits whole milliseconds.
  `time` is counted in steps of 100 nanoseconds and has no error
  (`GetSystemTimePreciseAsFileTime`, Windows 8).
- A poller watches sockets and nothing else: `watch` gives -1 for any
  other descriptor, as for a plain file, and a read of a pipe waits.
  Windows says of a socket whether it is ready and not when it becomes
  so; a poller keeps for each socket it watches what it has said, asks
  Windows about the others, and forgets what it said when a read, a
  write or an accept finds the socket not ready, which is when a caller
  waits for it. Each poller has its own record of what it watches, with
  the tags, so two pollers take nothing from each other, and a socket
  that is closed is watched by none. The record has a lock, which
  `watch`, `unwatch`, `poll` and the forgetting hold while they read
  and change it, and each watch has a number, so what Windows answered
  of a socket counts only for the watch there was when it was asked. A
  poller has a socket of its own, for single messages and connected to
  itself, that every wait of it asks about too. A waker is such a
  socket, and is not asked about: `wakeup` notes it in every poller
  that watches it and sends a byte to the socket of each, so one
  `wakeup` is one event in each of them, and a poller that waits with
  no limit waits until there is an event. A `watch` that another
  thread makes while a poller waits counts from its next wait on.
- A descriptor is one of 256, a socket too. Its number is taken with
  one atomic step before Windows is asked for the handle, and given
  back only when a close has finished, so threads that open at once get
  different numbers. A write to a socket takes
  all its bytes where Linux takes part of many.
- `cwd`, `real` and `self` write a path as Windows does, with its
  drive and `\`. `real` is the path made whole by `GetFullPathNameA`,
  without `..`; a link in it stays what it is. `kind` is never 4, and
  3 for whatever Windows keeps as a reparse point. `chmod` has nothing
  to do and gives 0 for a descriptor that is open.
- `seek`, `pwrite` and `truncate` are for a file that Windows has a
  handle for: -29 for a socket, -21 for a directory; `seek` and
  `pwrite` ask Windows what kind the handle is and answer -29 for all
  that is no file on a disk, a pipe and a console among it. A write of
  Windows moves the place of the handle it is given, so `pwrite` opens
  a second handle of the same file (`ReOpenFile`), writes with it and
  closes it: the place of the descriptor is not touched, whichever
  thread or process reads and writes it meanwhile, and a `pwrite`
  costs an open and a close.
  `sync` flushes a file that was opened to be written, -13 for one
  that was not. For a directory it opens a second handle of the same
  directory that may add a file to it and flushes that
  (`FlushFileBuffers`), which Windows 11 (build 26300, NTFS) answered
  with success on 2026-11-28, and with its error 5 for a handle that
  may only ask: so 0 says that Windows was asked and said yes, and a
  directory that lets no file be made, or a file system that refuses,
  is an error and not 0. The documents of Windows say of this call
  what it does for a file and a volume, and nothing of a directory;
  that the names are on the device after it was not tried with a
  loss of power. The time of `stat` at which anything of a file changed is the
  one NTFS keeps for it; the size is 0 for what is no file. `stat`
  and `fstat` ask Windows what kind the handle is, as `seek` does, and
  give the kind 4 for a pipe, a socket and a console, with 0 for the
  size and for both times: Windows keeps none for them, and says of a
  pipe what it says of a plain file.
- `lock` is a lock that Windows keeps on a file (`LockFileEx`), for
  one byte far behind any the file has, so that the file is read and
  written as ever: it keeps out the programs that ask the runtime for
  the lock and nothing else. Windows locks no directory, so the lock
  of a directory is that of the file `.ail-lock` in it, which the
  service makes if it is not there and which stays; the directory
  must let a file be made, and is removed only after that file. While
  a process has the file open for the lock, holding it or waiting,
  Windows refuses to remove the file and to give it another name,
  the file of a directory and a file that is locked itself, so one
  path is one lock for as long as it is held. Who
  may take a lock is who the file system lets open the file to read
  it, and two ways to write the path of one directory are one lock.
  `trylock` asks Windows for the same byte and not to wait
  (`LOCKFILE_FAIL_IMMEDIATELY`). Windows gives such a lock of a device
  too, of `NUL` among them, which would keep no process out: what is
  opened is asked its kind (`GetFileType`), and anything but a file
  on a disk is the error -22 of the table, the handle closed.
- `become` starts the program as a child that is held, with the input
  and the outputs of the process, waits for it and ends the process
  with its status, or with 128 and the number of what ended it:
  Windows puts no program in the place of another. Once the program
  is started the process closes every lock it has, so the program
  can take a lock the process held; its other descriptors stay open
  until it ends.
- The group of a child started with the flag 2 is a job of Windows of
  its own, which a process it starts cannot leave and of which the
  process that started the child has the only handle: `reap` closes
  it, and Windows does when that process ends. On Linux the group is
  one of the kernel, with a watcher, a process that waits for the end
  of a pipe from the process that started the child and then kills
  the group. It waits for the end of that process too, by a
  descriptor of it (Linux 5.3): a process that it made as a copy of
  itself, with `fork`, has the pipe as well until it runs a program
  or ends, and with an older kernel the group lives until then. The
  watcher joins the group, leaves a process of its own
  there and goes into a group of its own, so that what stops the
  group of the child, which stops every process in it, does not stop
  the watcher: a stopped group ends with the process that started
  its child too. The watcher kills the group by its number, which is
  that group and no other as long as the process it left there has
  not been taken, which the watcher alone can do; that process waits
  for the end of the pipe as well and kills the group it is in, for
  a watcher that was killed. The kernel keeps that process after its
  end only for a parent that has not asked to be rid of its children,
  so the watcher first gives the signal of a child that ends its
  first meaning, whatever the process that started it made of it.
  The child runs only once the watcher has done all that and says
  so, and a watcher that cannot join the group, leave that process
  there or go out of the group ends before, so that the child is one
  that ends with 127 and no program runs in a group that nothing
  outside it would end.
  The watcher keeps no other descriptor: a kernel that closes them by a
  range does (Linux 5.9), and with another the watcher closes those
  that `/proc/self/fd` names, or ends where that cannot be read. A
  program that makes a group of its own (`setsid`, `setpgid`) is out
  of it. `reap` takes such a child as any other and then kills the
  group by a descriptor of the child, kept since the start, which
  names that group and no other whatever becomes of the number
  (Linux 6.9). It then writes a byte to the pipe and closes it, and
  with an older kernel it is the watcher that kills the group, at
  that byte: the process that called
  `reap` sends no signal to a number that was the child's, which may
  be another group once the child is taken, by `reap` or by anything
  else in the process that takes children. `reap` keeps the child
  from every other `reap` until that is done, and takes the watcher
  by a descriptor of it where the kernel has one (Linux 5.4). It
  waits a second for the watcher, woken first in case something
  stopped it alone, and kills one that has not ended by then; the
  process the watcher left in the group then kills the group, unless
  the group is stopped and the kernel is an older one.
- `pipeerr` has nothing to do: there is no signal.
- `map` is a view (`MapViewOfFile`) of a mapping of the whole file
  that is closed once the view is there; `unmap` needs no size. A
  file is not cut while it is mapped: `truncate` is the error -5
  then, where Linux cuts it and the memory behind the new end is a
  fault. A file that is mapped may be removed, and another file given
  its name, as on Linux, and the memory stays the file it was mapped
  from: so Windows 11 (build 26300, NTFS) did on 2026-11-27, also
  with the mapping in one process and the rename in another
  (`rt_map_replace`). Wine 10.0 refuses that rename with -13, so the
  test is named in `tests/wine.skip`; what an older Windows does is
  not known here. Whether what `write` and `pwrite` write to the file afterwards
  is in the memory, Windows does not say: its documents leave open
  that a view and `WriteFile` agree. On NTFS at that build it was
  there, which the test `rt_map_written` asks of Linux alone, and a
  program for both platforms maps a file that nobody writes any
  more, and takes a new file under the name for new bytes.
- `random` asks `ProcessPrng` of `bcryptprimitives.dll` (Windows 10),
  which has no error, so every executable names that library too.
- `anon` is a file in the directory that Windows has for the
  temporary files of the user (`GetTempPathA`), with a name of 64
  bits from `random`, made only if no file has that name and removed
  by Windows when its last handle is closed, however the process
  ends (`FILE_FLAG_DELETE_ON_CLOSE`). So it has a name for as long as
  it is open, which a program of the same user could open it by; on
  Linux it is memory with none (`memfd_create`), which such a program
  reaches by the number of the process. The error is that of Windows
  if the directory is not there or lets no file be made.
- `kill` ends the process with a status of its own (`TerminateProcess`
  with 0xE0000009), which `reap` gives as -9, the number of the signal
  that ends a child on Linux. Only a child in the list of the runtime
  is ended, by its handle. On Linux the child is asked for by a
  descriptor of it where the kernel has one (Linux 5.3), which the
  signal then goes to, so that the number of a child that anything
  took meanwhile ends no other process. Where there is none, with
  an older kernel or in a process that has every descriptor it may
  have, the signal goes to the number only while the number is sure
  to be the child's: no `reap` begins during it, and a child that a
  `reap` of another thread waits for, or any child of a process
  that ignores the signal of its children or has the kernel take
  them (`SIG_IGN` or `SA_NOCLDWAIT` for `SIGCHLD`), is not ended:
  the result is the error that kept the descriptor away, -24 or -38
  among them, and the child is as it was. A program must not take
  the child with `sys` during such a `kill`, and must not change
  what the process does with `SIGCHLD` during it either: that is
  asked once, before the signal, and a process that began to ignore
  it between the two would have the kernel take a child that ends
  then. A program whose threads do either lets none of them do it
  while another is in `kill`.
- `openat` asks Windows by the handle of the directory
  (`NtCreateFile` with it as the root of the name), so what is opened
  is in the directory that was opened, whatever its path leads to
  since. The name is taken in the code page of the process, a `\` in
  it is refused as a `/` is, and capitals count as the file system
  has it, on NTFS not at all. What is opened is opened as itself
  where it is a reparse point, a link or a junction
  (`FILE_OPEN_REPARSE_POINT`), and asked for its attributes: such a
  thing is the error -40, and with 0x200000 of the kind 3 and the
  directory of no other `openat`, -20, though Windows says of a
  junction that it is a directory. A file is cut (512) only after
  that, by its handle. A file is shared with
  those that read, write, remove and rename it, and with 0x800000
  not with those that remove or rename it (no `FILE_SHARE_DELETE`).
  A directory opened so
  gets its path from Windows by its handle
  (`GetFinalPathNameByHandleA`), for `names`, which searches a path,
  and is opened so that Windows refuses to remove it and to give it
  another name while it is open: the path is its own for that time.
  A descriptor opened with 0x200000 is noted as one, since Windows
  has nothing like it: its handle may only be asked what it is, and
  the runtime gives -9 for a read, a write, a lock and the names of
  it, as the kernel of Linux does.
- What `openat` makes with 0x1000000 gets a security descriptor of
  its own from the runtime, where Windows otherwise gives a file the
  rights that its directory hands down, which may be more than the
  mode a program asked for: Windows does not look at a mode. The
  descriptor has one entry, everything for the user of the token of
  the process (`NtQueryInformationToken`), and is protected, so
  nothing of the directory is added to it. Of a directory the entry
  is handed down to what is made in it. Neither the system nor the
  administrators have an entry; an administrator can still take the
  thing over, as with every file. `open` and `mkdir` do not take the
  flag. The check `win_private` of `tests/win.sh` asks `icacls` for
  the rights, in a directory that hands down a right to read to
  everybody.
- What `openat` opens with 0x1000000 is asked for its owner and its
  rights (`NtQuerySecurityObject`, for which the handle is opened
  with the right to read them, so a thing whose rights the user may
  not read is -13). It is the user's alone to change when its owner
  is the user of the token, the system (S-1-5-18) or the
  administrators (S-1-5-32-544), and every entry that allows one of
  the rights 0x500d0156 names one of those three: to write it and to
  add to it, which of a directory is to make a file or a directory
  in it, to write its attributes, to remove what is in it or itself,
  and to write its rights or its owner. The system and the
  administrators are let be because they can take any thing of the
  machine whatever its rights say, and because a process that runs
  with the rights of an administrator makes things that the
  administrators own. An entry that refuses is not counted, so the
  answer may be no where Windows would refuse the others; an entry
  that is only handed down is not of the thing itself; an entry of
  another kind, and a thing with no list of rights, are a no. A
  volume that keeps no rights, FAT, says of every file that
  everybody may do everything: nothing is opened with the flag
  there. The check is of the thing that the handle is open on, at
  the time of the call: the directories above it are not asked, and
  nothing holds the rights as they were found.
- `fdpath` is what the link of the descriptor in `/proc/self/fd`
  leads to on Linux, so it is an error where `/proc` is not there,
  and a file of `anon` has no path. The kernel keeps the name a file
  was opened by and says it with ` (deleted)` behind it once that
  name is removed, whatever other names the file has, so the path is
  asked what is at it before it is given: -2 if that is not the file
  of the descriptor. The path is what it was when it was asked for,
  and a program that goes on from it opens below a descriptor
  (`openat`) and not by the path. On Windows it is the path that
  Windows has for the handle (`GetFinalPathNameByHandleA`), with its
  drive and `\` and without the `\\?\` that Windows puts in front, a
  share as `\\server\share`: where `real` keeps a link that is in a
  path, this path has none. Windows still has a path for a file that
  was removed and is open, and for a file of `anon`.
- `access` opens what the path leads to for the right that is asked,
  to read it or to read and execute it, which Windows refuses where
  the process has not that right, -13. A file to run must also start
  with the two bytes of a program of Windows, `MZ`, or it is -8:
  `start` gives Windows the file, and Windows runs nothing else by
  its path, a script least of all. A directory is opened too and is 0
  for both; a link or a junction whose directory is gone is -2, as
  every path that leads to nothing. On Linux it is the
  system call `access`, which asks for the user the process was
  started by, and a file may be run that the kernel then finds to be
  no program.
- `temp` is a file as `anon` makes it, in the directory that Windows
  has for the temporary files of the user (`GetTempPathA`), with
  `.tmp` behind its name and without the flag that has Windows remove
  it: the program removes it. On Linux the directory is `TMPDIR` of
  the environment if that is a path from the root, else `/tmp`, which
  every user writes to: the file is made with `O_EXCL`, so nothing
  that another user put at the name is opened, and with the mode
  0600. A file of `temp` is on a disk, where one of `anon` on Linux
  is memory: a program that gives another program bytes by a path
  uses it where the other program cannot be given a descriptor.
- `listenu` and `connectu` are the sockets of the Unix domain that
  Windows has since Windows 10 (1803), by the same functions as the
  other sockets: the path is a file of the file system, which
  `unlink` removes. `connectu` connects before it tells the socket
  not to wait, so the error of a path nobody listens at is that of
  Windows for it (-111, or -5 for one the runtime has no number
  for). The test `rt_unix` passed on Windows 11; it is named in
  `tests/wine.skip`, since Wine 10.0 makes no such socket.
- `pollns` waits whole milliseconds, as `poll` does: Windows is asked
  with a time in them (`WSAPoll`), so a time below one is one.
- `sendfd` and `recvfd` are not services of the runtime of Windows,
  and a program for it that names one is an `unknown service`:
  Windows passes a socket by the number of the process that is to
  have it (`WSADuplicateSocket`) and a handle by `DuplicateHandle`
  into a process that is known, which is another thing than a
  descriptor sent to whoever is at the other end.
- `lockfd` asks Windows for the byte that `lock` asks for, with the
  handle of the descriptor, and `become` lets go of it as of a lock
  of `lock`. The lock is of the file and not of its name: `open` and
  `openat` share a file with those that remove it or rename it, so
  a file that is locked may be given another name and a second file
  made and locked under the first name, as on Linux, where a
  program looks after its lock whether the name still leads to the
  file. A file opened with 0x800000 of `openat` keeps its name on
  Windows while it is open, as the file of `lock` does, and the
  name is then the lock's. A descriptor that has the lock and asks again gets -11
  there and 0 on Linux, where the lock is of the open file and a
  program that `start` gave the descriptor has it too; neither is to
  be counted on.

## Another platform

A directory `rt/<platform>/` with the same two files, written for that
platform, and a compiler that writes code for it, and the next number
for `platform` to give; the services, their
values, their results and their errors are those of this page.
