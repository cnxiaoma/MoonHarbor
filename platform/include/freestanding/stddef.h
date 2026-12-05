#ifndef MOONHARBOR_FREESTANDING_STDDEF_H
#define MOONHARBOR_FREESTANDING_STDDEF_H

typedef unsigned long size_t;
typedef long          ptrdiff_t;
typedef int           wchar_t;

#ifndef NULL
#define NULL ((void *)0)
#endif

#define offsetof(type, member) __builtin_offsetof(type, member)

#endif /* MOONHARBOR_FREESTANDING_STDDEF_H */
