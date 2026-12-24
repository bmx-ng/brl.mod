
#include "blitz.h"

//#define DEBUG_THREADS

#ifndef __EMSCRIPTEN__

#ifdef __APPLE__
#ifdef __has_builtin
#if __has_builtin(__atomic_compare_exchange_n) && __has_builtin(__atomic_fetch_add)
#define BB_APPLE_ATOMIC_BUILTINS
#endif
#endif
#ifndef BB_APPLE_ATOMIC_BUILTINS
#include <libkern/OSAtomic.h>
#endif
#endif

//***** Common *****

/* Native callbacks may arrive before the first bbThreadCreate call. */
int _bbNeedsLock;
bb_mutex_t _bbLock;

static int threadDataId;

static BBThread *threads;
static BBThread *deadThreads;

static BBThread *mainThread;

static void flushDeadThreads(void){
	BBThread **p=&deadThreads,*t;
	while( (t=*p)!=NULL ){
		if( t->detached ){
			*p=t->succ;
#ifdef _WIN32
			if( t->handle ) CloseHandle( t->handle );
#endif
			GC_FREE( t );
		}else{
			p=&t->succ;
		}
	}
}

static void addThread( BBThread *thread ){
	flushDeadThreads();
	thread->succ=threads;
	threads=thread;
}

static void removeThread( BBThread *thread ){
	bbExClearCache();
	BBThread **p=&threads,*t;
	while( (t=*p)!=NULL ){
		if( t==thread ){
			*p=t->succ;
			if( t->detached ){
#ifdef _WIN32
				if( t->handle ) CloseHandle( t->handle );
#endif
				GC_FREE( t );
			}else{
				t->succ=deadThreads;
				deadThreads=t;
			}
			break;
		}else{
			p=&t->succ;
		}
	}
}

static void markThreadDetached( BBThread *thread ){
	BB_LOCK
	thread->detached=1;
	flushDeadThreads();
	BB_UNLOCK
}

static void *GC_CALLBACK registerGCThread(struct GC_stack_base *base, void *arg){
	*(int *)arg = GC_register_my_thread(base);
	return NULL;
}

/* BDWGC's thread wrapper needs its registration until after our callback
   returns, when it stores the result and performs its own cleanup. */
static int acquireGCRegistration(void){
	int status;
	GC_call_with_stack_base(registerGCThread, &status);
	if( status!=GC_SUCCESS && status!=GC_DUPLICATE ) abort();
	return status==GC_SUCCESS;
}

int bbThreadAllocData(void){
	if( threadDataId<31 ) return ++threadDataId;
	return 0;
}

void bbThreadSetData( int index,BBObject *data ){
	bbThreadGetCurrent()->data[index]=data;
}

BBObject *bbThreadGetData( int index ){
	BBObject * data = bbThreadGetCurrent()->data[index];
	return data ? data : &bbNullObject;
}

//***** Windows threads *****
#ifdef _WIN32

static DWORD curThreadTls;

static DWORD WINAPI threadProc( void *p ){
	BBThread *thread=p;
	
	TlsSetValue( curThreadTls,thread );
	
	BBObject * result = thread->proc( thread->data[0] );
	thread->result = result;

	BB_LOCK
	removeThread( thread );
	BB_UNLOCK
	
	return 0;
}

void bbThreadPreStartup(void){
}

void bbThreadStartup(void){

	if( !bb_mutex_init( &_bbLock ) ) exit(-1);
	_bbNeedsLock=1;

	curThreadTls=TlsAlloc();

	BBThread *thread=GC_MALLOC_UNCOLLECTABLE( sizeof( BBThread ) );
	
	thread->proc=0;
	memset( thread->data,0,sizeof(thread->data) );
	thread->detached=0;
	thread->id=GetCurrentThreadId();
	if( !DuplicateHandle( GetCurrentProcess(),GetCurrentThread(),GetCurrentProcess(),&thread->handle,0,FALSE,DUPLICATE_SAME_ACCESS ) ){
		exit( -1 );
	}

	TlsSetValue( curThreadTls,thread );
	
	thread->succ=threads;
	threads=thread;
	mainThread=thread;
}

BBThread *bbThreadCreate( BBThreadProc proc,BBObject *data ){
	BBThread *thread=GC_MALLOC_UNCOLLECTABLE( sizeof( BBThread ) );
	
	thread->proc=proc;
	memset( thread->data,0,sizeof(thread->data) );
	thread->data[0]=data;
	thread->detached=0;
	thread->result = &bbNullObject;
	thread->handle=CreateThread( 0,0,threadProc,thread,CREATE_SUSPENDED,&thread->id );
	if( !thread->handle ){
		GC_FREE( thread );
		return NULL;
	}

	BB_LOCK
	addThread( thread );
	BB_UNLOCK

	return thread;
}

void bbThreadDetach( BBThread *thread ){
	markThreadDetached( thread );
}

BBObject *bbThreadWait( BBThread *thread ){
	if( WaitForSingleObject( thread->handle,INFINITE )==WAIT_OBJECT_0 ){
		DWORD res;
		if( GetExitCodeThread( thread->handle, &res ) ){
			BBObject *result=thread->result;
			markThreadDetached( thread );
			return result;
		}else{
			printf( "ERROR! bbThreadWait: GetExitCodeThread failed!\n" );
		}
	}else{
		printf( "ERROR! bbThreadWait: WaitForSingleObject failed!\n" );
	}
	printf( "LastError=%lu\n",(unsigned long)GetLastError() );
	
	return &bbNullObject;
}

BBThread *bbThreadGetMain(void){
	return mainThread;
}

BBThread *bbThreadGetCurrent(void){
	return TlsGetValue( curThreadTls );
}

int bbThreadSuspend( BBThread *thread ){
	return SuspendThread( thread->handle );
}

int bbThreadResume( BBThread *thread ){
	return ResumeThread( thread->handle );
}

#elif __SWITCH__

static __thread BBThread * bbThread;

void bbThreadPreStartup(void){
}

void bbThreadStartup(void) {
	if( !bb_mutex_init( &_bbLock ) ) exit(-1);
	_bbNeedsLock=1;

	BBThread *thread=GC_MALLOC_UNCOLLECTABLE( sizeof( BBThread ) );
	
	thread->proc=0;
	thread->detached=0;
	thread->handle=thrd_current();

	bbThread = thread;

	thread->succ=threads;
	threads=thread;
	mainThread=thread;
}

static BBObject * threadProc( void *p ){

	int ownsRegistration = acquireGCRegistration();

	BBThread *thread = p;
	
	bbThread = thread;
	
	BB_LOCK
	addThread( thread );
	BB_UNLOCK
	
#ifdef DEBUG_THREADS
	printf( "Thread %p added\n",thread );fflush( stdout );
#endif
	
	BBObject * ret=thread->proc( thread->data[0] );
	
	BB_LOCK
	removeThread( thread );
	BB_UNLOCK
	
#ifdef DEBUG_THREADS
	printf( "Thread %p removed\n",thread );fflush( stdout );
#endif
	
	if( ownsRegistration ) GC_unregister_my_thread();
	return ret;
}

BBThread * bbThreadCreate( BBThreadProc proc,BBObject *data ) {
	BBThread *thread=GC_MALLOC_UNCOLLECTABLE( sizeof( BBThread ) );
	memset( thread->data,0,sizeof(thread->data) );
	
	thread->proc=proc;
	thread->data[0]=data;
	thread->detached=0;
	if( thrd_create( &thread->handle,threadProc,thread ) == thrd_success ){
		return thread;
	}
	GC_FREE( thread );
	return 0;
}

void bbThreadDetach( BBThread *thread ) {
	thread->detached=1;
//	thrd_detach( thread->handle );
}

BBObject * bbThreadWait( BBThread *thread ) {
	BBObject *p=0;
	thread->detached=1;
	thrd_join( thread->handle,&p );
	return p;
}

BBThread * bbThreadGetMain(void) {
	return mainThread;
}

BBThread * bbThreadGetCurrent(void) {
	return bbThread;
}

int bbThreadResume( BBThread *thread ) {
	(void)thread;
	return 0;
}

//***** POSIX threads *****
#else

#include <unistd.h>
#include <signal.h>

#if __linux__
#define MUTEX_RECURSIVE 1
#elif __APPLE__
#define MUTEX_RECURSIVE 2
#define MUTEX_POLICY_FIRSTFIT 3
#elif __SWITCH__
#define MUTEX_RECURSIVE 1
#elif __HAIKU__
#define MUTEX_RECURSIVE 3
#endif

pthread_mutexattr_t _bb_mutexattr;

static BBThread *threads;
static pthread_key_t curThreadTls;

void bbThreadPreStartup(void){
	if( pthread_mutexattr_init( &_bb_mutexattr )!=0 ) exit(-1);
	if( pthread_mutexattr_settype( &_bb_mutexattr,MUTEX_RECURSIVE )!=0 ) exit(-1);
#if __APPLE__
	// can fail on 10.13 or lower, which we ignore
	pthread_mutexattr_setpolicy_np(&_bb_mutexattr, MUTEX_POLICY_FIRSTFIT);
#endif
}

void bbThreadStartup(void){

	if( pthread_key_create( &curThreadTls,0 )!=0 ) exit(-1);

	if( !bb_mutex_init( &_bbLock ) ) exit(-1);
	_bbNeedsLock=1;
		
	BBThread *thread=(BBThread *)GC_MALLOC_UNCOLLECTABLE( sizeof( BBThread ) );
	memset( thread->data,0,sizeof(thread->data) );
	
	thread->proc=0;
	thread->detached=0;
	thread->handle=pthread_self();

	pthread_setspecific( curThreadTls,thread );
	
	thread->succ=threads;
	threads=thread;
	mainThread=thread;
}

static void *threadProc( void *p ){

	int ownsRegistration = acquireGCRegistration();

	BBThread *thread=(BBThread *)p;
	
	pthread_setspecific( curThreadTls,thread );
	
	BB_LOCK
	addThread( thread );
	BB_UNLOCK
	
#ifdef DEBUG_THREADS
	printf( "Thread %p added\n",thread );fflush( stdout );
#endif
	
	void *ret=thread->proc( thread->data[0] );
	
	BB_LOCK
	removeThread( thread );
	BB_UNLOCK
	
#ifdef DEBUG_THREADS
	printf( "Thread %p removed\n",thread );fflush( stdout );
#endif
	
	if( ownsRegistration ) GC_unregister_my_thread();
	return ret;
}

BBThread *bbThreadCreate( BBThreadProc proc,BBObject *data ){
	BBThread *thread=GC_MALLOC_UNCOLLECTABLE( sizeof( BBThread ) );
	memset( thread->data,0,sizeof(thread->data) );
	
	thread->proc=proc;
	thread->data[0]=data;
	thread->detached=0;
	if( pthread_create( &thread->handle,0,threadProc,thread )==0 ){
		return thread;
	}
	GC_FREE( thread );
	return 0;
}

void bbThreadDetach( BBThread *thread ){
	if( pthread_detach( thread->handle )==0 ) markThreadDetached( thread );
}

BBObject *bbThreadWait( BBThread *thread ){
	void *result=NULL;
	if( pthread_join( thread->handle,&result )!=0 ) return &bbNullObject;
	markThreadDetached( thread );
	return result;
}

BBThread *bbThreadGetMain(void){
	return mainThread;
}

BBThread *bbThreadGetCurrent(void){
	return pthread_getspecific( curThreadTls );
}

int bbThreadResume( BBThread *thread ){
	(void)thread;
	return 0;
}
#endif

#ifndef __SWITCH__
/* Native callbacks can be nested on an already registered thread. Keep
   their extra state private so the public BBThread layout stays unchanged. */
typedef struct {
	BBThread thread;
	BBThread *previous;
	int ownsRegistration;
} BBThreadRegistration;

static void setCurrentThread( BBThread *thread ){
#ifdef _WIN32
	if( !TlsSetValue(curThreadTls, thread) ) abort();
#else
	if( pthread_setspecific(curThreadTls, thread) ) abort();
#endif
}

BBThread *bbThreadRegister( bb_thread_t id ){
	int ownsRegistration = acquireGCRegistration();
	BBThreadRegistration *registration = GC_MALLOC_UNCOLLECTABLE(sizeof(*registration));
	if( !registration ) abort();
	BBThread *thread = &registration->thread;
	registration->previous = bbThreadGetCurrent();
	registration->ownsRegistration = ownsRegistration;
#ifdef _WIN32
	thread->id = id;
#else
	thread->handle = id;
#endif
	setCurrentThread(thread);
	BB_LOCK
	addThread(thread);
	BB_UNLOCK
	return thread;
}

void bbThreadUnregister( BBThread *thread ){
	BBThreadRegistration *registration = (BBThreadRegistration *)thread;
	int ownsRegistration = registration->ownsRegistration;
	setCurrentThread(registration->previous);
	BB_LOCK
	/* No BlitzMax caller will join a native callback. */
	thread->detached=1;
	removeThread(thread);
	BB_UNLOCK
	if( ownsRegistration ) GC_unregister_my_thread();
}
#endif

//***** Atomic ops *****
int bbAtomicCAS( volatile int *addr,int old,int new_val ){
#if defined(BB_APPLE_ATOMIC_BUILTINS)
	return __atomic_compare_exchange_n(addr, &old, new_val, 0, __ATOMIC_RELAXED, __ATOMIC_RELAXED);
#elif defined(__APPLE__)
	return OSAtomicCompareAndSwap32(old, new_val, addr);
#else
	return __sync_bool_compare_and_swap(addr, old, new_val);
#endif
}

int bbAtomicAdd( volatile int *p,int incr ){
#if defined(BB_APPLE_ATOMIC_BUILTINS)
	return __atomic_fetch_add(p, incr, __ATOMIC_RELAXED);
#elif defined(__APPLE__)
	// Recover the old value from the atomic result, even if the add wrapped.
	unsigned int updated = (unsigned int)OSAtomicAdd32(incr, p);
	return (int)(updated - (unsigned int)incr);
#else
	return __sync_fetch_and_add(p, incr);
#endif
}

#else

/* WebAssembly builds are single-threaded for now. These operations support
   runtime bookkeeping without requiring shared-memory atomics. */
int bbAtomicCAS( volatile int *addr,int old,int new_val ){
	if( *addr!=old ) return 0;
	*addr=new_val;
	return 1;
}

int bbAtomicAdd( volatile int *addr,int incr ){
	int old=*addr;
	*addr=old+incr;
	return old;
}

#endif // __EMSCRIPTEN__

void bbAtomicAddUnsigned( volatile unsigned int *target,int incr ){
#if defined(__EMSCRIPTEN__)
	*target += (unsigned int)incr;
#elif defined(BB_APPLE_ATOMIC_BUILTINS)
	__atomic_fetch_add(target, (unsigned int)incr, __ATOMIC_RELAXED);
#elif defined(__APPLE__)
	// OSAtomic only exposes signed 32-bit addition. It updates the same bits.
	OSAtomicAdd32(incr, (volatile int32_t *)target);
#else
	__sync_fetch_and_add(target, (unsigned int)incr);
#endif
}
