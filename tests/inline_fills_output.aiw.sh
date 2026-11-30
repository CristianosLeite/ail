# A body compiled where it is called is code for lines that are read
# again: a call of 8 bytes in a function is here the 21 system calls of
# the function it calls, 149 bytes, and 990,000 of them are more than
# the output holds, in a source below its own limit. The compiler says
# so and writes nothing.
printf 'fn f\n'
yes 'sys getpid' | head -n 21
printf 'end\nfn g\n'
yes '	call f' | head -n 990000
printf 'end\ncall g\n'
