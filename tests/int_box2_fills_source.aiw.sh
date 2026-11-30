# as many box2 as 8 MiB of source hold, each the line that has the most
# code for its bytes of all lines, 286 for 18: four values that are a
# const of 64 bits, 10 bytes each, and a result kept in a var. The
# output has room for 16 bytes of code for each of the source, which
# the wide form of a statement would not leave if each statement had it
# whole: a program has it once and a statement calls it. The values are
# no addresses, so the program goes over the statements;
# int_ssd2_fills_source runs its own.
printf 'var x\nconst c 0x123456789abcdef\njmp e\n'
yes 'box2 c c c c as x' | head -n 466030
printf '#aa\nlabel e\nrt write 1 "ok\\n"\n'
