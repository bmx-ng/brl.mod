SuperStrict
Framework BRL.StandardIO
Import BRL.PolledInput
Import BRL.SystemDefault
Import BRL.Threads

Function Check(ok:Int,reason:String)
	If Not ok Then Throw reason
End Function

Function Game()
	Check(KeyDown(65) And KeyHit(65)=1 And Not KeyHit(65),"key")
	Check(MouseX()=10 And MouseY()=24 And MouseXSpeed()=10 And MouseYSpeed()=24,"position")
	Check(MouseDown(1) And MouseHit(1)=1 And Not MouseHit(1),"button")
	Check(GetChar()=97 And Not GetChar(),"text")
	Check(MouseZ()=-3 And MouseZSpeed()=-3 And Not MouseZSpeed(),"wheel")
End Function

Function Worker:Object(data:Object)
	Check(GetPolledInputContext()=Null,"thread inherited scope")
	SetPolledInputContext(New TPolledInputContext)
	Return "ok"
End Function

EnablePolledInput()
SetAutoPoll(False)
EmitEvent(CreateEvent(EVENT_KEYDOWN,Null,65))
EmitEvent(CreateEvent(EVENT_KEYCHAR,Null,97))
EmitEvent(CreateEvent(EVENT_MOUSEMOVE,Null,0,0,10,24))
EmitEvent(CreateEvent(EVENT_MOUSEDOWN,Null,1))
EmitEvent(CreateEvent(EVENT_MOUSEWHEEL,Null,-3))
Local context:TPolledInputContext=New TPolledInputContext
context.SetKey(65,True)
context.SetKey(65,True,True)
context.AddChar(97)
context.SetPointer(10.5,24)
context.SetButton(1,True)
context.AddWheel(-3)
Local previous:TPolledInputContext=SetPolledInputContext(context)
Try
	Check(String(WaitThread(CreateThread(Worker,Null)))="ok","worker")
	Game()
	context.AddMotion(0.6,-2.25)
	Check(MouseXSpeed()=0 And MouseYSpeed()=-2,"relative motion")
	context.AddMotion(0.6,-0.8)
	Check(MouseXSpeed()=1 And MouseYSpeed()=-1 And MouseX()=10,"fractional remainder")
	Local outer:TPolledInputContext=SetPolledInputContext(New TPolledInputContext)
	Try
		Check(Not KeyDown(65) And Not MouseDown(1),"nested isolation")
		FlushKeys()
		FlushMouse()
	Finally
		SetPolledInputContext(outer)
	End Try
	FlushKeys(False)
	Check(KeyDown(65) And MouseDown(1),"restore")
	FlushKeys()
	FlushMouse()
	Check(Not KeyDown(65) And Not MouseDown(1) And Not MouseZ(),"flush")
Finally
	SetPolledInputContext(previous)
End Try
Game()
DisablePolledInput()
Print "Scoped polling checks passed"
