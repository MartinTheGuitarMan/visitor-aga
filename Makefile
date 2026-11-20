# Assemble with vasm (Motorola syntax), output straight into the emulated drive
VASM  ?= vasmm68k_mot
OUT   := ../hd
SRC   := $(wildcard src/*.s)
EXES  := $(patsubst src/%.s,$(OUT)/%,$(SRC))

all: $(EXES)

$(OUT)/%: src/%.s
	$(VASM) -Fhunkexe -m68020 -nosym -o $@ $<

clean:
	rm -f $(EXES)

.PHONY: all clean
