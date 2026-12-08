# Standalone host checks; no CUDA SDK or GPU needed.
.PHONY: test-jagged-bmm-attn
test-jagged-bmm-attn:
	mkdir -p build
	$(CC) $(CPPFLAGS) $(CFLAGS) -std=c11 -Wall -Wextra -Werror $(LDFLAGS) \
		test_rt_cuda_jagged_bmm_attn.c $(LDLIBS) -o build/test_rt_cuda_jagged_bmm_attn
	./build/test_rt_cuda_jagged_bmm_attn
