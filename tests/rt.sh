#!/bin/sh
# Check the runtime beyond what its services do, which the tests rt_*
# run: how the compiler named by AILC (default build/ailc) puts it into
# an executable (docs/runtime.md), and that the library, the command
# ail and the tools ask their platform for nothing but through the
# runtime: no file of lib/, cli/ or tools/ has a sys statement. And
# that pollns waits a time in parts where one wait does not hold it.
set -u
cd "$(dirname "$0")/.." || exit 1
ailc=${AILC:-build/ailc}
mkdir -p build/tests
tmp=$(mktemp -d build/tests/rt.XXXXXX) || exit 1
trap 'rm -rf "$tmp"' EXIT
trap 'exit 1' HUP INT TERM
fail=0

say() {
    if [ "$2" -eq 0 ]; then echo "ok   $1"; else echo "FAIL $1"; fail=1; fi
}

# an executable is the header, the code of the runtime, which ends where
# the code of a program stood in a line of the cache behind the header
# alone, and the program: the empty program is two instructions. Its
# first line would keep the stack, and does nothing in a program that
# never asks for it; a program that asks has it.
: | "$ailc" > "$tmp/empty" 2> /dev/null
r=0
all=$(wc -c < "$tmp/empty")
[ "$all" -gt 183 ] && [ $(( (all - 183) % 64 )) -eq 0 ] || r=1
[ "$(od -An -tu8 -j24 -N8 "$tmp/empty" | tr -d ' ')" -eq 176 ] || r=1
[ "$(od -An -tx1 -j176 -N10 "$tmp/empty" | tr -d ' \n')" = 660f1f84000000000090 ] || r=1
chmod +x "$tmp/empty"
"$tmp/empty" || r=1
printf 'args as p\n' | "$ailc" > "$tmp/args" 2> /dev/null
[ "$(od -An -tx1 -j176 -N3 "$tmp/args" | tr -d ' \n')" = 488d05 ] || r=1
[ "$(od -An -tx1 -j183 -N3 "$tmp/args" | tr -d ' \n')" = 488920 ] || r=1
# and the state of the runtime is memory of a program only if a service
# that keeps something there is called
mem() { od -An -tu8 -j160 -N8 "$1" | tr -d ' '; }
[ "$(mem "$tmp/empty")" -eq 0 ] || r=1
[ "$(mem "$tmp/args")" -gt 0 ] || r=1
printf 'rt write 1 "x"\nrt clock as t\n' | "$ailc" > "$tmp/clock" 2> /dev/null
[ "$(mem "$tmp/clock")" -gt 0 ] || r=1
printf 'buf b 16\nrt write 1 b 16\n' | "$ailc" > "$tmp/buf" 2> /dev/null
[ "$(mem "$tmp/buf")" -eq 16 ] || r=1
printf 'buf b 16\nalloc 8 as p\n' | "$ailc" > "$tmp/alloc" 2> /dev/null
[ "$(mem "$tmp/alloc")" -gt 16 ] || r=1
# a statement with a wide form keeps what the processor has there
printf 'buf b 16\nssd2 b b 8 as x\n' | "$ailc" > "$tmp/wide" 2> /dev/null
[ "$(mem "$tmp/wide")" -gt 16 ] || r=1
say rt_in_executable $r

# Which form of a statement ran, no result says: both give the same
# number. So the first instruction of the wide form of ssd2 and of box2,
# vpxor xmm0, xmm0, xmm0, is made one that no processor has (ud2) in an
# executable, once: a program has each wide form once. Where the
# processor has AVX2 the program must then end by that instruction for
# a run of 16 elements, and nowhere for a run of 15, which has no wide
# round, or with the byte rt_wide set to 1, which keeps a statement to
# its narrow form; where it has none, nowhere at all.
# What the processor has is asked by an executable that the compiler
# did not write, in the place the programs run in, since the file
# /proc/cpuinfo is of the machine and a program under an emulator sees
# another processor: WIDE_RUN names a command that runs both, such as
# "qemu-x86_64 -cpu Nehalem". The executable is a header of ELF and
# these instructions as GNU as writes them, and ends with the status 2
# for AVX2 that the system keeps the registers of, else 1:
#   mov edi, 1 ; xor eax, eax ; cpuid ; cmp eax, 7 ; jb 1f ; mov eax, 1
#   cpuid ; and ecx, 0x18000000 ; cmp ecx, 0x18000000 ; jne 1f
#   xor ecx, ecx ; xgetbv ; and eax, 6 ; cmp eax, 6 ; jne 1f
#   mov eax, 7 ; xor ecx, ecx ; cpuid ; shr ebx, 5 ; and ebx, 1
#   lea edi, [rbx + 1] ; 1: mov eax, 60 ; syscall
r=0
wide_at() { LC_ALL=C grep -obUaP "$2\x72.\xc5\xf9\xef\xc0\xc5\xd1\xef\xed" "$1" | cut -d: -f1; }
wide_run() {    # <statement> <bytes of its sub, as grep reads them> <first line> <count>
    printf 'buf a 64\n%s\n%s %s as x\n%s %s as x\n' "$3" "$1" "$4" "$1" "$4" | "$ailc" > "$tmp/w" 2> /dev/null || return 99
    at=$(wide_at "$tmp/w" "$2")
    [ "$(printf '%s\n' "$at" | grep -c .)" -eq 1 ] || return 98
    printf '\017\013' | dd of="$tmp/w" bs=1 seek=$((at + 6)) conv=notrunc 2> /dev/null || return 97
    chmod +x "$tmp/w"
    # the shell that waits for it says how it ended, and nobody wants its
    # memory in a file
    ( ulimit -c 0; ${WIDE_RUN:-} "$tmp/w"; exit $? ) 2> /dev/null
}
printf '\177\105\114\106\002\001\001\000\000\000\000\000\000\000\000\000\002\000\076\000\001\000\000\000\170\000\100\000\000\000\000\000\100\000\000\000\000\000\000\000\000\000\000\000\000\000\000\000\000\000\000\000\100\000\070\000\001\000\100\000\000\000\000\000\001\000\000\000\005\000\000\000\000\000\000\000\000\000\000\000\000\000\100\000\000\000\000\000\000\000\100\000\000\000\000\000\301\000\000\000\000\000\000\000\301\000\000\000\000\000\000\000\000\020\000\000\000\000\000\000\277\001\000\000\000\061\300\017\242\203\370\007\162\064\270\001\000\000\000\017\242\201\341\000\000\000\030\201\371\000\000\000\030\165\037\061\311\017\001\320\203\340\006\203\370\006\165\022\270\007\000\000\000\061\311\017\242\301\353\005\203\343\001\215\173\001\270\074\000\000\000\017\005' > "$tmp/asks"
chmod +x "$tmp/asks"
${WIDE_RUN:-} "$tmp/asks" 2> /dev/null
case $? in
2) ill=132;;
1) ill=0;;
*) ill=0; r=1;;
esac
for w in 'ssd2 a a|\x48\x83\xee\x10' 'box2 a a a|\x48\x83\xea\x10'; do
    wide_run "${w%%|*}" "${w##*|}" 'x=0' 16; [ $? -eq $ill ] || r=1
    wide_run "${w%%|*}" "${w##*|}" 'x=0' 15; [ $? -eq 0 ] || r=1
    wide_run "${w%%|*}" "${w##*|}" 'storeb rt_wide 1' 16; [ $? -eq 0 ] || r=1
done
say rt_wide_form_runs $r

# a program runs with no descriptor open, and says so by its status
printf 'rt write 1 "x" as n\nrt exit 0-n\n' | "$ailc" > "$tmp/closed" 2> /dev/null
chmod +x "$tmp/closed"
"$tmp/closed" <&- >&- 2>&-
[ $? -eq 9 ]
say rt_runs_without_descriptors $?

# a time of pollns that one wait of the kernel does not hold is waited
# in parts, which no test can wait for as it is: a runtime whose wait
# holds 5 milliseconds and whose kernel is said to have no epoll_pwait2
# is compiled into a compiler, and tests/rt_pollns, which waits 20
# milliseconds for nothing, must end with its status there, neither
# early nor never
r=0
tab=$(printf '\t')
mkdir "$tmp/parts"
sed -e 's/^const rt_pollmax .*/const rt_pollmax 5/' -e "s/^${tab}sys rt_epollpwait2 .*/${tab}rt_r=-38/" \
    rt/linux-x86_64/rt.aiw > "$tmp/parts/rt.aiw"
[ "$(diff rt/linux-x86_64/rt.aiw "$tmp/parts/rt.aiw" | grep -c '^>')" -eq 2 ] || r=1
{ rt/source.sh rtsrc "$tmp/parts/rt.aiw" && rt/source.sh rttail rt/linux-x86_64/state.aiw; } > "$tmp/parts/source.aiw" || r=1
"$ailc" target=compiler/linux-x86_64 "rt=$tmp/parts" < compiler/ailc.aiw > "$tmp/ailc-parts" 2> /dev/null || r=1
chmod +x "$tmp/ailc-parts"
"$tmp/ailc-parts" < tests/rt_pollns.aiw > "$tmp/pollns" 2> /dev/null || r=1
chmod +x "$tmp/pollns"
timeout 20 "$tmp/pollns"
[ $? -eq "$(cat tests/rt_pollns.code)" ] || r=1
say rt_pollns_in_parts $r

# the library is the same on every platform, and so are the command
# ail and the tools
for d in lib cli tools; do
    out=$(grep -n '^[[:space:]]*sys ' $(find $d -name '*.aiw') /dev/null)
    [ -z "$out" ]
    r=$?
    case $d in lib) say rt_library_has_no_sys $r ;; *) say rt_${d}_has_no_sys $r ;; esac
    [ $r -eq 0 ] || echo "$out" | sed 's/^/     /'
done

exit $fail
