CC      = gcc
FC      = gfortran
GNAT    = gnatmake
FFLAGS  = -O2 -fopenacc -ffree-form
CFLAGS  = -O2 -Wall
ADAFLAGS = -O2 -gnat2022

SRC_FORTRAN = src/fortran
SRC_ADA     = src/ada
BUILD_DIR   = build

.PHONY: all fortran ada clean wasm web run

all: fortran ada

fortran: $(BUILD_DIR)/hello_quantel

$(BUILD_DIR)/hello_quantel: $(SRC_FORTRAN)/quantel_physics.f90 $(SRC_FORTRAN)/hello_quantel.f90 | $(BUILD_DIR)
	$(FC) $(FFLAGS) -o $@ $^

ada: $(BUILD_DIR)/quantel_host

$(BUILD_DIR)/quantel_host: $(SRC_ADA)/quantel_host.adb $(SRC_ADA)/frame_buffer.ads $(SRC_ADA)/frame_buffer.adb $(SRC_ADA)/gpu_bridge.ads $(SRC_ADA)/gpu_bridge.adb $(SRC_FORTRAN)/quantel_physics.f90 | $(BUILD_DIR)
	$(FC) $(FFLAGS) -c $(SRC_FORTRAN)/quantel_physics.f90 -o $(BUILD_DIR)/quantel_physics.o
	$(GNAT) $(ADAFLAGS) -aI$(SRC_ADA) -aO$(BUILD_DIR) -o $(BUILD_DIR)/quantel_host $(SRC_ADA)/quantel_host -largs $(BUILD_DIR)/quantel_physics.o -lgfortran

$(BUILD_DIR):
	mkdir -p $(BUILD_DIR)

wasm: $(BUILD_DIR)/quantel_physics.js $(BUILD_DIR)/quantel_physics.wasm

$(BUILD_DIR)/quantel_physics.js: $(SRC_FORTRAN)/quantel_physics.f90 | $(BUILD_DIR)
	@if command -v emcc > /dev/null 2>&1; then \
		emcc -O2 -s WASM=1 -s EXPORTED_FUNCTIONS='["_wave_step","_inject_brush","_subtractive_mix","_temporal_decay","_chromatic_dispersion"]' -o $@ $<; \
	else \
		echo "emcc not found. Install Emscripten: https://emscripten.org"; \
		exit 1; \
	fi

web: web/index.html src/webgpu/main.js src/webgpu/compute_shader.wgsl src/webgpu/render_shader.wgsl
	@echo "WebGPU renderer ready in web/"
	@echo "Serve with: python3 -m http.server 8080 --directory ."

run: fortran
	./$(BUILD_DIR)/hello_quantel

clean:
	rm -rf $(BUILD_DIR) quantel_output.ppm
