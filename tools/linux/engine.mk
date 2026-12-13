# Builds the engine on Linux. Run through tools/linux/build.sh, which sets LLVM_ROOT.
R    := $(abspath $(dir $(lastword $(MAKEFILE_LIST)))/../..)
OUT  ?= $(R)/bin/linux
O    := $(OUT)/obj
L    ?= $(LLVM_ROOT)
SRC  := $(shell find $(R)/src -name '*.cpp')
OBJ  := $(patsubst $(R)/src/%.cpp,$(O)/%.o,$(SRC))
Z    := $(patsubst $(R)/dependencies/zlib/%.c,$(O)/z/%.o,$(wildcard $(R)/dependencies/zlib/*.c))
FLAGS := -std=c++23 -O1 -DNDEBUG -I$(R)/include -I$(L)/include -I$(R)/dependencies/zlib -I$(R)/dependencies/libcurl/include

$(OUT)/os: $(OBJ) $(Z) $(R)/tools/linux/engine.mk
	g++ -o $@ $(OBJ) $(Z) -L$(L)/lib -lLLVM-23 -lcurl -ldl -lpthread -lxml2 -lquadmath -Wl,-rpath,'$$ORIGIN/lib' -Wl,-rpath,$(L)/lib -Wl,-rpath-link,$(L)/lib
$(O)/%.o: $(R)/src/%.cpp
	@mkdir -p $(dir $@)
	g++ $(FLAGS) -MMD -c $< -o $@
$(O)/z/%.o: $(R)/dependencies/zlib/%.c
	@mkdir -p $(dir $@)
	gcc -O2 -c $< -o $@
-include $(OBJ:.o=.d)
