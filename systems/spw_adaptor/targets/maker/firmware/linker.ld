MEMORY
{
  ENVM (rx)  : ORIGIN = 0x00000000, LENGTH = 256K
  ESRAM (rwx): ORIGIN = 0x20000000, LENGTH = 64K
}

ENTRY(Reset_Handler)

SECTIONS
{
  .text : {
    KEEP(*(.isr_vector))
    *(.text*)
    *(.rodata*)
    _etext = .;
  } > ENVM

  _sidata = LOADADDR(.data);

  .data : {
    _sdata = .;
    *(.data*)
    _edata = .;
  } > ESRAM AT> ENVM

  .bss : {
    _sbss = .;
    *(.bss*)
    *(COMMON)
    _ebss = .;
  } > ESRAM

  _estack = ORIGIN(ESRAM) + LENGTH(ESRAM);
}
