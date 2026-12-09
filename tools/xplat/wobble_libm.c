// A stand-in for another computer's maths library, for Linux.
//
// Windows', the Mac's and Linux's maths libraries round sin, cos, pow, exp,
// log, atan2 and the rest differently in the last bit. Preloaded into Godot
// (LD_PRELOAD), this one answers every such call one bit off what glibc says,
// so a replay played with it and without it differ exactly where the game
// leans on the system's maths, as Linux and Windows do, without a Windows
// machine. tools/xplat/wobble.sh builds and runs it; docs/REPLAYS.md, "Across
// computers", says how it's used.
//
//   cc -O2 -fno-builtin -shared -fPIC -o wobble_libm.so wobble_libm.c -ldl -lm
// (-fno-builtin: else the compiler turns sincos's sin and cos back into a call to sincos)
#define _GNU_SOURCE
#include <dlfcn.h>
#include <math.h>
#include <stdlib.h>

static double nudge(double v) { return (isfinite(v) && v != 0.0) ? nextafter(v, INFINITY) : v; }
static float nudgef(float v) { return (isfinite(v) && v != 0.0f) ? nextafterf(v, INFINITY) : v; }

#define WOBBLE1(name)                                                   \
    double name(double x) {                                             \
        static double (*real)(double);                                  \
        if (!real) real = (double (*)(double))dlsym(RTLD_NEXT, #name);  \
        return nudge(real(x));                                          \
    }                                                                   \
    float name##f(float x) {                                            \
        static float (*real)(float);                                    \
        if (!real) real = (float (*)(float))dlsym(RTLD_NEXT, #name "f"); \
        return nudgef(real(x));                                         \
    }

#define WOBBLE2(name)                                                                \
    double name(double x, double y) {                                                \
        static double (*real)(double, double);                                       \
        if (!real) real = (double (*)(double, double))dlsym(RTLD_NEXT, #name);       \
        return nudge(real(x, y));                                                    \
    }                                                                                \
    float name##f(float x, float y) {                                                \
        static float (*real)(float, float);                                          \
        if (!real) real = (float (*)(float, float))dlsym(RTLD_NEXT, #name "f");      \
        return nudgef(real(x, y));                                                   \
    }

WOBBLE1(sin)
WOBBLE1(cos)
WOBBLE1(tan)
WOBBLE1(asin)
WOBBLE1(acos)
WOBBLE1(atan)
WOBBLE1(exp)
WOBBLE1(exp2)
WOBBLE1(log)
WOBBLE1(log2)
WOBBLE1(log10)
WOBBLE2(atan2)
WOBBLE2(pow)
WOBBLE2(hypot)

void sincos(double x, double *s, double *c) {
    *s = sin(x);
    *c = cos(x);
}

void sincosf(float x, float *s, float *c) {
    *s = sinf(x);
    *c = cosf(x);
}
