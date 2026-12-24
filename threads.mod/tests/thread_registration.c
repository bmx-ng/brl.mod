/* Simulate a native library entering BlitzMax without a GC thread wrapper. */
#define GC_NO_THREAD_REDIRECTS
#ifndef GC_THREADS
#define GC_THREADS
#endif
#include "../../blitz.mod/blitz.h"

/* Unregistering a nested callback may discard idle frames, but the
   enclosing jump target must still be usable after collection. */
static int nestedCallback(bb_thread_t id) {
	bbExTry {
	case 0: {
		BBThread *inner = bbThreadRegister(id);
		if (!inner || bbThreadGetCurrent() != inner) {
			bbExLeave();
			return 0;
		}
		bbExEnter();
		bbExLeave();
		bbThreadUnregister(inner);
		GC_gcollect();
		bbExThrow(&bbNullObject);
	}
	case 1:
		return bbExCatch() == &bbNullObject;
	}
	return 0;
}

int bmx_test_exception_frame_reuse(void) {
	BBExJmpBuf *saved = bbExEnter();
	memset(saved, 0x5a, sizeof(*saved));
	bbExLeave();
	BBExJmpBuf *next = bbExEnter();
	int ok = next == saved && bbExStatus() == 1;
	for (size_t i = 0; i < sizeof(*next); ++i) {
		if (((unsigned char *)next)[i]) ok = 0;
	}
	bbExLeave();
	return ok;
}

#ifdef _WIN32
static DWORD WINAPI registrationTest(void *arg) {
	bb_thread_t id = GetCurrentThreadId();
#else
static void *registrationTest(void *arg) {
	bb_thread_t id = pthread_self();
#endif
	int *result = arg;
	int initiallyRegistered = GC_thread_is_registered();
	BBThread *outer = bbThreadRegister(id);
	if (!outer || !GC_thread_is_registered() || bbThreadGetCurrent() != outer) return 0;

	/* The inner registration must leave both outer registrations intact. */
	if (!nestedCallback(id)) return 0;
	if (!GC_thread_is_registered() || bbThreadGetCurrent() != outer) return 0;
	bbThreadUnregister(outer);
	*result = GC_thread_is_registered() == initiallyRegistered && !bbThreadGetCurrent();
	return 0;
}

int bmx_test_thread_registration(void) {
	int result = 0;
#ifdef _WIN32
	HANDLE worker = CreateThread(NULL, 0, registrationTest, &result, 0, NULL);
	if (!worker) return 0;
	DWORD wait = WaitForSingleObject(worker, INFINITE);
	CloseHandle(worker);
	if (wait != WAIT_OBJECT_0) return 0;
#else
	pthread_t worker;
	if (pthread_create(&worker, NULL, registrationTest, &result)) return 0;
	if (pthread_join(worker, NULL)) return 0;
#endif
	return result;
}
