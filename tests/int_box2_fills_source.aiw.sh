# as many box2 as 8 MiB of source hold, each the line that has the most
# code for its bytes, 272 for 18: three addresses of a buffer, a number
# and a result kept in a var. The output has room for 16 bytes of code
# for each of the source, which the wide form of a statement would not
# leave if each statement had it whole: a program has it once and a
# statement calls it. Every one runs.
printf 'var x\nbuf a 8\n'
yes 'box2 a a a 1 as x' | head -n 466032
printf 'rt write 1 "ok\\n"\n'
