# Stop nvflash 5.867 (linux x64) after it has merged the new GOP into the ROM and
# verified the certificate, before it touches the chip. Then dump its memory.
#
#   gdb -q -batch -x capture.gdb --args ./nvflash --updateuefi gop-gm2xx.efirom
#
# Answer y at the nvflash prompt. The address is specific to that nvflash build
# (sha256 754693fb8f833be75601f95cb08a6e0cf538053cce84ab69020ec74ae96a6e70).
set pagination off
set confirm off
handle SIGTTOU nostop noprint pass
handle SIGTTIN nostop noprint pass
break *0x571649
run
gcore nvflash.core
kill
quit
