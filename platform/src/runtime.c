/* MoonHarbor — freestanding runtime shim for MoonBit on GD32VF103.
 *
 * MoonBit's native backend normally links the host prebuilt runtime
 * (libruntime.a, built for x86-64) together with the host libc. Neither is
 * usable on a 32 KB SRAM microcontroller, so this file provides a minimal
 * freestanding replacement for exactly the entry points the generated C
 * code references.
 *
 * Design constraints that follow from the target:
 *   - No garbage collector: the GD32VF103 has 32 KB of SRAM, which cannot
 *     host a tracing GC. Reference counting is therefore a no-op and the
 *     heap is a bump allocator. MoonBit code in this project must avoid
 *     constructs that require collection.
 *   - No filesystem, no processes, no sockets: the shim only provides the
 *     console and the allocator.
 */
#include <stdint.h>
#include <stddef.h>
#include <string.h>

#include "moonbit.h"
#include "moonharbor_bare.h"

/* Defined at the bottom of this file. */
_Noreturn void moonbit_panic(void);

/* ------------------------------------------------------------ heap ---- */
/* The linker script reserves 8 KB of SRAM between .bss and the stack. */
extern char __heap_start[];
extern char __heap_end[];

static uint32_t heap_cursor;

static void heap_init(void) {
  heap_cursor = (uint32_t)(uintptr_t)__heap_start;
}

void *malloc(size_t size) {
  if (size == 0u) {
    return NULL;
  }
  if (heap_cursor == 0u) {
    heap_init();
  }
  /* 8-byte alignment keeps the MoonBit value representation happy. */
  size = (size + 7u) & ~(size_t)7u;
  uint32_t start = (heap_cursor + 7u) & ~7u;
  if ((uint64_t)start + (uint64_t)size > (uint64_t)(uintptr_t)__heap_end) {
    mh_uart_puts("\n[moonharbor] out of memory\n");
    mh_halt();
  }
  heap_cursor = start + (uint32_t)size;
  return (void *)(uintptr_t)start;
}

void free(void *ptr) {
  /* Bump allocator: nothing to do. */
  (void)ptr;
}

void *libc_malloc(size_t size) { return malloc(size); }
void libc_free(void *ptr) { free(ptr); }

/* ------------------------------------------- freestanding C library ---- */
void *memset(void *dst, int c, size_t n) {
  unsigned char *p = (unsigned char *)dst;
  for (size_t i = 0; i < n; i++) {
    p[i] = (unsigned char)c;
  }
  return dst;
}

void *memcpy(void *dst, const void *src, size_t n) {
  unsigned char *d = (unsigned char *)dst;
  const unsigned char *s = (const unsigned char *)src;
  for (size_t i = 0; i < n; i++) {
    d[i] = s[i];
  }
  return dst;
}

void *memmove(void *dst, const void *src, size_t n) {
  unsigned char *d = (unsigned char *)dst;
  const unsigned char *s = (const unsigned char *)src;
  if (d < s) {
    for (size_t i = 0; i < n; i++) {
      d[i] = s[i];
    }
  } else {
    for (size_t i = n; i > 0; i--) {
      d[i - 1] = s[i - 1];
    }
  }
  return dst;
}

int memcmp(const void *s1, const void *s2, size_t n) {
  const unsigned char *a = (const unsigned char *)s1;
  const unsigned char *b = (const unsigned char *)s2;
  for (size_t i = 0; i < n; i++) {
    if (a[i] != b[i]) {
      return (int)a[i] - (int)b[i];
    }
  }
  return 0;
}

size_t strlen(const char *s) {
  const char *p = s;
  while (*p) {
    p++;
  }
  return (size_t)(p - s);
}

int strcmp(const char *s1, const char *s2) {
  while (*s1 && *s1 == *s2) {
    s1++;
    s2++;
  }
  return (int)(unsigned char)*s1 - (int)(unsigned char)*s2;
}

void abort(void) {
  mh_uart_puts("\n[moonharbor] abort\n");
  mh_halt();
}

void exit(int status) {
  (void)status;
  mh_halt();
}

/* GCC emits references to these for static initialisers. */
void __libc_init_array(void) {}
void __libc_fini_array(void) {}

/* --------------------------------------------------- MoonBit runtime ---- */
void moonbit_runtime_init(int argc, char **argv) {
  (void)argc;
  (void)argv;
  heap_init();
}

void moonbit_flush_cycles(void) {
  /* The cycle counter is a free-running hardware counter on the Nuclei
   * N200; there is nothing to flush. */
}

void moonbit_drop_object(void *obj) {
  /* No garbage collector: dropping an object is a no-op. */
  (void)obj;
}

void moonbit_incref(void *obj) { (void)obj; }
void moonbit_decref(void *obj) { (void)obj; }
void moonbit_incref_value_enum_loop(void *p) { (void)p; }
void moonbit_decref_value_enum_loop(void *p) { (void)p; }

/* The MoonBit object header (see <moonbit.h>): the reference count word
 * packs the block kind into its low two bits and a 27 bit count into the
 * rest, the meta word carries the length of an array. */
#define MH_MOONBIT_RC_KIND_MASK ((uint32_t)3)
#define MH_MOONBIT_RC_COUNT_SHIFT 5u

void *moonbit_malloc_array(enum moonbit_block_kind kind, int elem_size_shift,
                            int32_t len) {
  if (len < 0) {
    moonbit_panic();
  }
  /* One extra element for the terminator of strings and bytes. */
  int padding = elem_size_shift < 2 ? 1 : 0;
  size_t alloc_size = ((size_t)len + (size_t)padding) << elem_size_shift;
  struct moonbit_object *obj = (struct moonbit_object *)malloc(
      alloc_size + sizeof(struct moonbit_object));
  obj->rc = (int32_t)(((uint32_t)kind & MH_MOONBIT_RC_KIND_MASK) |
                       ((uint32_t)1 << MH_MOONBIT_RC_COUNT_SHIFT));
  obj->meta = (uint32_t)len;
  return obj + 1;
}

/* MoonBit strings are UTF-16 code unit arrays. The compiler allocates the
 * buffer of an integer to string conversion through this entry point, so
 * without it the MoonBit side cannot print a number at all. */
moonbit_string_t moonbit_make_string(int32_t len, uint16_t value) {
  uint16_t *str =
      (uint16_t *)moonbit_malloc_array(moonbit_BLOCK_KIND_VAL_ARRAY, 1, len);
  for (int32_t i = 0; i < len; i++) {
    str[i] = value;
  }
  str[len] = 0;
  return str;
}

/* A fresh, zeroed buffer for the compiler to build a string in. */
moonbit_string_t moonbit_make_string_raw(int32_t len) {
  uint16_t *str =
      (uint16_t *)moonbit_malloc_array(moonbit_BLOCK_KIND_VAL_ARRAY, 1, len);
  for (int32_t i = 0; i <= len; i++) {
    str[i] = 0;
  }
  return str;
}

/* Byte string literals (b"...") are allocated raw and then filled in by the
 * generated code. */
moonbit_bytes_t moonbit_make_bytes_raw(int32_t len) {
  uint8_t *bytes =
      (uint8_t *)moonbit_malloc_array(moonbit_BLOCK_KIND_VAL_ARRAY, 0, len);
  for (int32_t i = 0; i <= len; i++) {
    bytes[i] = 0;
  }
  return bytes;
}

/* The counterpart of make_bytes_raw: a buffer of len identical bytes. */
moonbit_bytes_t moonbit_make_bytes(int32_t len, int value) {
  moonbit_bytes_t bytes = moonbit_make_bytes_raw(len);
  for (int32_t i = 0; i < len; i++) {
    bytes[i] = (uint8_t)value;
  }
  return bytes;
}

/* String concatenation. Both operands are UTF-16 code unit arrays whose
 * length lives in the object header, so the compiler's static literals work
 * here as well. */
moonbit_string_t moonbit_add_string(moonbit_string_t s1, moonbit_string_t s2) {
  int32_t len1 = Moonbit_array_length(s1);
  int32_t len2 = Moonbit_array_length(s2);
  moonbit_string_t res = moonbit_make_string_raw(len1 + len2);
  for (int32_t i = 0; i < len1; i++) {
    res[i] = s1[i];
  }
  for (int32_t i = 0; i < len2; i++) {
    res[len1 + i] = s2[i];
  }
  return res;
}

/* The garbage collector's layout table.
 *
 * This is a *variable*, not a function: the generated code declares it as
 * 'extern const uint32_t *moonbit_layout_table;' and assigns it inside
 * moonbit_init(). Defining it as a function instead would let the linker
 * place it in .text, where moonbit_init() would then overwrite the
 * function's own code with a pointer. */
const uint32_t *moonbit_layout_table = 0;

void *moonbit_get_cli_args(void) {
  /* Bare metal has no command line. */
  return NULL;
}

/* ------------------------------------------------------- console I/O ---- */
static void put_utf8(uint32_t cp) {
  if (cp < 0x80u) {
    mh_uart_write_byte((uint8_t)cp);
  } else if (cp < 0x800u) {
    mh_uart_write_byte((uint8_t)(0xC0u | (cp >> 6)));
    mh_uart_write_byte((uint8_t)(0x80u | (cp & 0x3Fu)));
  } else if (cp < 0x10000u) {
    mh_uart_write_byte((uint8_t)(0xE0u | (cp >> 12)));
    mh_uart_write_byte((uint8_t)(0x80u | ((cp >> 6) & 0x3Fu)));
    mh_uart_write_byte((uint8_t)(0x80u | (cp & 0x3Fu)));
  } else {
    mh_uart_write_byte((uint8_t)(0xF0u | (cp >> 18)));
    mh_uart_write_byte((uint8_t)(0x80u | ((cp >> 12) & 0x3Fu)));
    mh_uart_write_byte((uint8_t)(0x80u | ((cp >> 6) & 0x3Fu)));
    mh_uart_write_byte((uint8_t)(0x80u | (cp & 0x3Fu)));
  }
}

/* MoonBit strings are UTF-16 code unit arrays. */
void moonbit_println(moonbit_string_t str) {
  if (str == NULL) {
    mh_uart_puts("(null)\n");
    return;
  }
  int32_t len = Moonbit_array_length(str);
  for (int32_t i = 0; i < len; i++) {
    uint32_t cp = str[i];
    if (cp >= 0xD800u && cp <= 0xDBFFu && (i + 1) < len) {
      uint32_t low = str[i + 1];
      if (low >= 0xDC00u && low <= 0xDFFFu) {
        cp = 0x10000u + ((cp - 0xD800u) << 10) + (low - 0xDC00u);
        i++;
      }
    }
    put_utf8(cp);
  }
  mh_uart_write_byte((uint8_t)'\n');
}

void moonbit_eprintln(moonbit_string_t str) {
  mh_uart_puts("[error] ");
  moonbit_println(str);
}

_Noreturn void moonbit_panic(void) {
  mh_uart_puts("\n[moonharbor] MoonBit panic - halted\n");
  mh_halt();
}
