// Unity builds include this from several files
#pragma once

#include <stdint.h>

// C only: <ios> declares std::internal and std::locale::global, which these
// would turn into static. C++ code uses static or an anonymous namespace.
#ifndef __cplusplus
#define internal static
#define global static
#endif
#define persistent static

// Unsigned integers
typedef uint8_t u8;
typedef uint16_t u16;
typedef uint32_t u32;
typedef uint64_t u64;

// 32 bit boolean
typedef uint32_t b32;

// Signed integers
typedef int8_t i8;
typedef int16_t i16;
typedef int32_t i32;
typedef int64_t i64;

// Decimals
typedef float r32;
typedef double r64;
