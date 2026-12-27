/* Older MinGW defaults hide the Vista condition variable declarations.
   Request them before blitz.h includes Windows headers so x86 uses WINAPI. */
#if defined(_WIN32) && (!defined(_WIN32_WINNT) || _WIN32_WINNT < 0x0600)
#undef _WIN32_WINNT
#define _WIN32_WINNT 0x0600
#endif

#include <brl.mod/blitz.mod/blitz.h>
#include <errno.h>

//***** Threads *****
BBThread *threads_CreateThread( BBThreadProc entry,BBObject *data ){
	BBThread *thread=bbThreadCreate( entry,data );
	if( thread ) bbThreadResume( thread );
	return thread;
}

void threads_DetachThread( BBThread *thread ){
	bbThreadDetach( thread );
}

BBObject *threads_WaitThread( BBThread *thread ){
	return bbThreadWait( thread );
}

//***** Mutexes *****
bb_mutex_t *threads_CreateMutex(){
	bb_mutex_t *mutex=malloc( sizeof(bb_mutex_t) );
	if( mutex && bb_mutex_init( mutex ) ) return mutex;
	free( mutex );
	return 0;
}

void threads_CloseMutex( bb_mutex_t *mutex ){
	bb_mutex_destroy( mutex );
	free( mutex );
}

void threads_LockMutex( bb_mutex_t *mutex ){
	bb_mutex_lock( mutex );
}

void threads_UnlockMutex( bb_mutex_t *mutex ){
	bb_mutex_unlock( mutex );
}

int threads_TryLockMutex( bb_mutex_t *mutex ){
	return bb_mutex_trylock( mutex );
}

//***** Semaphores *****
#ifndef __APPLE__
bb_sem_t *threads_CreateSemaphore( int count ){
	bb_sem_t *sem=malloc( sizeof(bb_sem_t) );
	if( sem && bb_sem_init( sem,count ) ) return sem;
	free( sem );
	return 0;
}

void threads_CloseSemaphore( bb_sem_t *sem ){
	bb_sem_destroy( sem );
	free( sem );
}

void threads_WaitSemaphore( bb_sem_t *sem ){
#if defined(__linux__) || defined(__HAIKU__)
	while( bb_sem_wait( sem ) == -1 && errno == EINTR ){}
#else
	bb_sem_wait( sem );
#endif
}

void threads_PostSemaphore( bb_sem_t *sem ){
	bb_sem_post( sem );
}
#endif
//***** CondVars *****
#ifdef _WIN32

int threads_TimedWaitSemaphore( bb_sem_t *sem, int millisecs ){

	int res = bb_sem_timed_wait( sem, millisecs );
	if (res == WAIT_TIMEOUT) {
		return 1;
	} else if (res == WAIT_FAILED) {
		return -1;
	}
	return 0;
}

CONDITION_VARIABLE *threads_CreateCond(){
	CONDITION_VARIABLE *cond=malloc( sizeof( CONDITION_VARIABLE ) );
	if( cond ) InitializeConditionVariable( cond );
	return cond;
}

void threads_CloseCond( CONDITION_VARIABLE *cond ){
	free( cond );
}

void threads_WaitCond( CONDITION_VARIABLE *cond,bb_mutex_t *mutex ){
	SleepConditionVariableCS( cond,mutex,INFINITE );
}

int threads_TimedWaitCond( CONDITION_VARIABLE *cond,bb_mutex_t *mutex,int millisecs ){
	if( SleepConditionVariableCS( cond,mutex,millisecs ) ) return 0;
	return GetLastError()==ERROR_TIMEOUT ? 1 : -1;
}

void threads_SignalCond( CONDITION_VARIABLE *cond ){
	WakeConditionVariable( cond );
}

void threads_BroadcastCond( CONDITION_VARIABLE *cond ){
	WakeAllConditionVariable( cond );
}

#elif __SWITCH__

cnd_t *threads_CreateCond(){
	cnd_t *cond=malloc( sizeof(cnd_t) );
	if( cond && cnd_init( cond )==thrd_success ) return cond;
	free( cond );
	return 0;
}

void threads_CloseCond( cnd_t *cond ){
	free( cond );
}

void threads_WaitCond( cnd_t *cond,bb_mutex_t *mutex ){
	cnd_wait( cond,mutex );
}

void threads_SignalCond( cnd_t *cond ){
	cnd_signal( cond );
}

void threads_BroadcastCond( cnd_t *cond ){
	cnd_broadcast( cond );
}

#else

pthread_cond_t *threads_CreateCond(){
	pthread_cond_t *cond=malloc( sizeof( pthread_cond_t ) );
	if( cond && pthread_cond_init( cond,NULL )==0 ) return cond;
	free( cond );
	return 0;
}

void threads_CloseCond( pthread_cond_t *cond ){
	pthread_cond_destroy( cond );
	free( cond );
}

void threads_WaitCond( pthread_cond_t *cond,bb_mutex_t *mutex ){
	pthread_cond_wait( cond,mutex );
}

void threads_SignalCond( pthread_cond_t *cond ){
	pthread_cond_signal( cond );
}

void threads_BroadcastCond( pthread_cond_t *cond ){
	pthread_cond_broadcast( cond );
}

static int threads_GetDeadline( struct timespec *ts,int millisecs ){
	if( clock_gettime( CLOCK_REALTIME,ts ) == -1 ) return -1;

	ts->tv_sec += millisecs / 1000;
	BBInt64 nsec = ts->tv_nsec + ((millisecs % 1000) * 1000000L);
	ts->tv_sec += nsec / 1000000000L;
	ts->tv_nsec = nsec % 1000000000L;
	if( ts->tv_nsec < 0 ){
		--ts->tv_sec;
		ts->tv_nsec += 1000000000L;
	}
	return 0;
}

int threads_TimedWaitCond(pthread_cond_t *cond,bb_mutex_t *mutex, int millisecs) {
	struct timespec ts;
	if( threads_GetDeadline( &ts,millisecs ) == -1 ) return -1;

	int res = pthread_cond_timedwait(cond, mutex, &ts);

	if (res == 0) {
		return 0;
	} else if (res == ETIMEDOUT) {
		return 1;
	}

	return -1;	
}

#endif

#if __linux__ || __HAIKU__
int threads_TimedWaitSemaphore( bb_sem_t *sem, int millisecs ){
	struct timespec ts;
	if( threads_GetDeadline( &ts,millisecs ) == -1 ) return -1;

	int res;
	do {
		res = sem_timedwait( sem,&ts );
	} while( res == -1 && errno == EINTR );

	if (res == 0) {
		return 0;
	} else if (errno == ETIMEDOUT) {
		return 1;
	}

	return -1;
}
#endif
