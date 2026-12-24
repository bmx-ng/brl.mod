
#ifndef BLITZ_EX_H
#define BLITZ_EX_H

#include "blitz_types.h"

#ifdef __cplusplus
extern "C"{
#endif

#if defined(_MSC_VER)
#define BB_NORETURN __declspec(noreturn)
#elif defined(__GNUC__) || defined(__clang__)
#define BB_NORETURN __attribute__((noreturn))
#else
#define BB_NORETURN
#endif

#if __APPLE__
#if __i386__
#define BB_ARGP 1
void*	bbArgp( int offset );
#endif
#endif

#ifdef __MINGW64__
#if __clang__
typedef jmp_buf BBExJmpBuf;
#else
typedef intptr_t BBExJmpBuf[5];
#endif
#else
typedef jmp_buf BBExJmpBuf;
#endif

// setjmp must execute in the caller. Keep this macro free of local names
// because it wraps generated code that can use the original source names.
#if defined(__MINGW64__) && !defined(__clang__)
#define bbExTry switch(__builtin_setjmp(*bbExEnter()) ? bbExStatus() : 0)
#elif defined(__APPLE__)
#define bbExTry switch(_setjmp(*bbExEnter()))
#else
#define bbExTry switch(setjmp(*bbExEnter()))
#endif
BBExJmpBuf* bbExEnter();
BB_NORETURN void bbExThrow( BBObject *p );
BB_NORETURN void bbExThrowCString( const char *p );
void        bbExLeave();
void        bbExClearCache(void);
int         bbExStatus();
BBObject*   bbExCatchAndReenter();
BBObject*   bbExCatch();

//void	_bbExEnter( void *_cpu_state );
//void*	_bbExThrow( void *_cpu_state,void *p );

#ifdef __cplusplus
}
#endif

#endif
