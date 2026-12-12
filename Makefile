# Assemble with vasm (Motorola syntax), output straight into the emulated drive.
# The newest step lands up front in DEV:, everything older in DEV:old/
VASM  ?= vasmm68k_mot
OUT   := ../hd
NAMES := $(patsubst src/%.s,%,$(wildcard src/*.s))
NEW   := $(shell cd src && ls step*.s | sort -V | tail -1 | sed 's/\.s$$//')
OLD   := $(filter-out $(NEW),$(NAMES))

all: $(OUT)/$(NEW) $(addprefix $(OUT)/old/,$(OLD))
	@rm -f $(addprefix $(OUT)/,$(OLD))

$(OUT)/old/%: src/%.s
	@mkdir -p $(OUT)/old
	$(VASM) -Fhunkexe -m68020 -nosym -o $@ $<

$(OUT)/%: src/%.s
	$(VASM) -Fhunkexe -m68020 -nosym -o $@ $<

clean:
	rm -f $(addprefix $(OUT)/,$(NAMES)) $(addprefix $(OUT)/old/,$(NAMES))

.PHONY: all clean
