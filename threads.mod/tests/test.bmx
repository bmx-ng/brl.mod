SuperStrict

Framework brl.standardio
Import BRL.Threads
Import BRL.Time
Import BRL.System
Import BRL.MaxUnit

New TTestSuite.run()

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
