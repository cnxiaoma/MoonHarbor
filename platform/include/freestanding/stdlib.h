#ifndef MOONHARBOR_FREESTANDING_STDLIB_H
#define MOONHARBOR_FREESTANDING_STDLIB_H

#include <stddef.h>

void *malloc(size_t size);
void  free(void *ptr);
void  abort(void);
void  exit(int status);

#endif /* MOONHARBOR_FREESTANDING_STDLIB_H */
