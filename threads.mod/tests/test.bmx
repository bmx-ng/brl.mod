SuperStrict

Framework brl.standardio
Import BRL.Threads
Import BRL.Time
Import BRL.System
Import BRL.MaxUnit

?win32 Or macos Or linux
Import BRL.LinkedList
Import "thread_registration.c"

Extern "C"
	Function bmx_test_thread_registration:Int()
	Function bmx_test_exception_frame_reuse:Int()
End Extern
?

New TTestSuite.run()

?win32 Or macos Or linux
Type TThreadRegistrationTest Extends TTest

	Field startGate:TSemaphore
	Field finished:TSemaphore

	Method DetachedWorkers_ExitDuringFinalizableAllocations() { test }
		startGate = TSemaphore.Create(0)
		finished = TSemaphore.Create(0)
		For Local i:Int = 1 To 32
			Local worker:TThread = CreateThread(DetachedWorker, Self)
			AssertNotNull(worker)
			worker.Detach()
			startGate.Post()
			AssertEquals(0, finished.TimedWait(5000), "Detached worker did not finish")
			' Allocate finalizable objects while the native thread wrapper exits.
			For Local j:Int = 1 To 32
				New TList
			Next
			If i Mod 4 = 0 Then GCCollect()
		Next
	End Method

	Function DetachedWorker:Object(data:Object)
		Local owner:TThreadRegistrationTest = TThreadRegistrationTest(data)
		owner.startGate.Wait()
		If GCThreadIsRegistered() Then owner.finished.Post()
		Return Null
	End Function

	Method ReusedExceptionFrameClearsSavedRegisters() { test }
		AssertTrue(bmx_test_exception_frame_reuse(), "Reused exception frames must not retain saved registers")
	End Method

	Method ExceptionFramesAreThreadLocal() { test }
		startGate = TSemaphore.Create(0)
		finished = TSemaphore.Create(0)
		Try
			Local worker:TThread = CreateThread(ExceptionWorker, Self)
			AssertNotNull(worker)
			AssertEquals(0, finished.TimedWait(5000), "Worker did not enter Try")
			GCCollect()
			startGate.Post()
			AssertTrue(worker.Wait() = Self)
			Throw "main"
		Catch ex:String
			AssertEquals("main", ex)
			Return
		End Try
		Fail("Expected the main thread exception")
	End Method

	Function ExceptionWorker:Object(data:Object)
		Local owner:TThreadRegistrationTest = TThreadRegistrationTest(data)
		Try
			owner.finished.Post()
			owner.startGate.Wait()
			Throw "worker"
		Catch ex:String
			If ex = "worker" Then Return owner
		End Try
		Return Null
	End Function

	Method NativeThread_RestoresOuterRegistration() { test }
		AssertTrue(bmx_test_thread_registration(), "Native thread registration must preserve its caller's GC and TLS state")
	End Method

End Type
?

Type TAtomicTest Extends TTest

	Method AtomicAdd_ReturnsPreviousValue() { test }
		Local value:Int = 10

		AssertEquals(10, AtomicAdd(value, 3))
		AssertEquals(13, value)
		AssertEquals(13, AtomicAdd(value, -15))
		AssertEquals(-2, value)
		AssertEquals(-2, AtomicAdd(value, 0))
		AssertEquals(-2, value)
	End Method

End Type

Type TSemaphoreTest Extends TTest

	Method TimedWait_HandlesTimeoutAcrossSecondBoundary() { test }
		Const timeoutMs:Int = 250
		Const minimumElapsedMs:ULong = 200

		Local phase:ULong = CurrentUnixTime() Mod 1000

		While phase < 800 Or phase >= 900
			Delay 1
			phase = CurrentUnixTime() Mod 1000
		Wend

		Local semaphore:TSemaphore = TSemaphore.Create(0)
		AssertTrue(semaphore <> Null, "Semaphore creation should succeed")

		Local started:ULong = CurrentUnixTime()
		Local result:Int = semaphore.TimedWait(timeoutMs)
		Local elapsed:ULong = CurrentUnixTime() - started

		AssertTrue(elapsed >= minimumElapsedMs, "TimedWait should not return before the timeout expires")
		AssertEquals(1, result, "TimedWait should report a timeout")
	End Method

End Type

Type TCondVarTest Extends TTest

	Method SignalAfterTimeout_DoesNotWakeTheNextWait() { test }
		Local mutex:TMutex = TMutex.Create()
		Local condition:TCondVar = TCondVar.Create()
		AssertNotNull(mutex)
		AssertNotNull(condition)

		mutex.Lock()
		Local first:Int = condition.TimedWait(mutex, 10)
		condition.Signal()
		Local second:Int = condition.TimedWait(mutex, 10)
		mutex.Unlock()
		condition.Close()
		mutex.Close()

		AssertEquals(1, first, "An unsignalled wait should time out")
		AssertEquals(1, second, "A signal without waiters should not carry over")
	End Method

End Type

Type TThreadWaitTest Extends TTest

	Method Wait_ReturnsWorkerResult() { test }
		Local value:Object = "worker result"
		Local thread:TThread = CreateThread(ReturnData, value)
		AssertNotNull(thread)
		AssertTrue(thread.Wait() = value)
		AssertFalse(thread.Running())
	End Method

	Function ReturnData:Object(data:Object)
		Return data
	End Function

End Type
