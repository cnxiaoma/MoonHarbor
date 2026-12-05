#ifndef MOONHARBOR_FREESTANDING_MATH_H
#define MOONHARBOR_FREESTANDING_MATH_H

/* MoonBit's generated C includes <math.h> for the numeric primitives it
 * emits. On bare metal we only need the declarations; the definitions live
 * in the MoonBit runtime or are inlined by the compiler. */
double fabs(double x);
double floor(double x);
double ceil(double x);
double sqrt(double x);
double pow(double x, double y);
double fmod(double x, double y);

float fabsf(float x);
float floorf(float x);
float ceilf(float x);
float sqrtf(float x);

#endif /* MOONHARBOR_FREESTANDING_MATH_H */
