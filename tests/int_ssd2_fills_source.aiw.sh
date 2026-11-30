# as many ssd2 as 8 MiB of source hold, with the result kept in a var:
# see int_box2_fills_source
printf 'var x\nbuf a 8\n'
yes 'ssd2 a a 1 as x' | head -n 524286
printf 'rt write 1 "ok\\n"\n'
