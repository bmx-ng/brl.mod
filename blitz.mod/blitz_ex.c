#include "blitz.h"

typedef struct BBExEnv{
	BBExJmpBuf buf;
	BBObject *ex;
	int jmp_status;
	struct BBExEnv *previous;
}BBExEnv;

/* A saved register may be the only reference to an object used after
   longjmp. TLS alone is not a portable GC root. Keep each active frame
   scanned and at a stable address until its matching catch or leave. */
#if defined(_MSC_VER)
static __declspec(thread) BBExEnv *exStack;
#elif defined(__EMSCRIPTEN__) && !defined(__EMSCRIPTEN_PTHREADS__)
static BBExEnv *exStack;
#else
static BBThreadLocal BBExEnv *exStack;
#endif

BBExJmpBuf *bbExEnter(){
	BBExEnv *env=(BBExEnv*)GC_MALLOC_UNCOLLECTABLE( sizeof(BBExEnv) );
	if( !env ) abort();
	env->previous=exStack;
	env->jmp_status=1;
	exStack=env;
	return &env->buf;
}

void bbExLeave(){
	BBExEnv *env=exStack;
	exStack=env->previous;
	GC_FREE( env );
}

BBObject* bbExCatchAndReenter(){
	/* Keep the original jump target active for a throw from Catch. */
	exStack->jmp_status=2;
	return exStack->ex;
}

BBObject* bbExCatch(){
	BBObject *ex=exStack->ex;
	bbExLeave();
	return ex;
}

void bbExThrow( BBObject *p ){
	BBExEnv *env=exStack;
	if( !env ) bbOnDebugUnhandledEx( p );

	/* The handler consumes the frame after longjmp, or reuses it for Finally. */
	env->ex=p;
#ifdef __MINGW64__
#ifdef __clang__
	longjmp(env->buf, env->jmp_status);
#else
	__builtin_longjmp(env->buf, 1); // only allows status 1
#endif
#elif __APPLE__
	_longjmp(env->buf, env->jmp_status);
#else
	longjmp(env->buf, env->jmp_status);
#endif
}

int bbExStatus(){
	return exStack->jmp_status;
}

void bbExThrowCString( const char *p ){
	bbExThrow( (BBObject*)bbStringFromCString( p ) );
}
