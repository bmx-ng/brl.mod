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
#define EX_CACHE_LIMIT 4
typedef struct {
	BBExEnv *top;
	BBExEnv *idle[EX_CACHE_LIMIT];
	int count;
	int limit;
} BBExStack;

#if defined(_MSC_VER)
static __declspec(thread) BBExStack exStack;
#elif defined(__EMSCRIPTEN__) && !defined(__EMSCRIPTEN_PTHREADS__)
static BBExStack exStack;
#else
static BBThreadLocal BBExStack exStack;
#endif

/* Only cache on threads with a BRL.Blitz teardown path. A native
   callback may unregister while an outer handler is still active. */
void bbExClearCache(void){
	exStack.limit=0;
	while( exStack.count ){
		BBExEnv *env=exStack.idle[--exStack.count];
		exStack.idle[exStack.count]=NULL;
		GC_FREE( env );
	}
}

static BBExEnv *newFrame(void){
#ifndef __EMSCRIPTEN__
	if( bbThreadGetMain() && bbThreadGetCurrent() ) exStack.limit=EX_CACHE_LIMIT;
#endif
	BBExEnv *env=(BBExEnv*)GC_MALLOC_UNCOLLECTABLE( sizeof(BBExEnv) );
	if( !env ) abort();
	return env;
}

BBExJmpBuf *bbExEnter(){
	BBExEnv *env;
	if( exStack.count ){
		env=exStack.idle[--exStack.count];
		exStack.idle[exStack.count]=NULL;
	}else{
		env=newFrame();
	}
	env->previous=exStack.top;
	env->jmp_status=1;
	exStack.top=env;
	return &env->buf;
}

void bbExLeave(){
	BBExEnv *env=exStack.top;
	exStack.top=env->previous;
	if( exStack.count<exStack.limit ){
		/* Idle frames are still scanned. Drop saved registers and the exception. */
		memset( env,0,sizeof(*env) );
		exStack.idle[exStack.count++]=env;
	}else{
		GC_FREE( env );
	}
}

BBObject* bbExCatchAndReenter(){
	/* Keep the original jump target active for a throw from Catch. */
	exStack.top->jmp_status=2;
	return exStack.top->ex;
}

BBObject* bbExCatch(){
	BBObject *ex=exStack.top->ex;
	bbExLeave();
	return ex;
}

void bbExThrow( BBObject *p ){
	BBExEnv *env=exStack.top;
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
	return exStack.top->jmp_status;
}

void bbExThrowCString( const char *p ){
	bbExThrow( (BBObject*)bbStringFromCString( p ) );
}
