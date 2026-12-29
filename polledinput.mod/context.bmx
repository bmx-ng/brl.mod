Rem
bbdoc: Independent keyboard, character, pointer and wheel state for an event-driven host.
about: Feed only events routed to this context. Activate it with #SetPolledInputContext
while calling game code. Polling an active context never pumps the system event queue.
Use one instance per input destination and update it on the thread that polls it.
End Rem
Type TPolledInputContext
	Private
	Field keys:Byte[256], presses:Int[256]
	Field buttons:Byte[32], clicks:Int[32]
	Field chars:Int[256], head:Int, count:Int
	Field position:Double[3], pending:Double[3]
	Public
	Rem
	bbdoc: Records a key transition. Repeats never generate additional hits.
	param: key BlitzMax key code.
	param: down True for a press or repeat.
	param: repeated True for an automatic repeat.
	End Rem
	Method SetKey(key:Int,down:Int,repeated:Int=False)
		If UInt(key)>=256 Then Return
		If down And Not keys[key] And Not repeated Then presses[key]:+1
		keys[key]=down<>0
	End Method

	Rem
	bbdoc: Enqueues a character for GetChar. The queue holds 256 characters.
	param: code Character code from the host.
	End Rem
	Method AddChar(code:Int)
		If count=256 Then Return
		chars[(head+count) & 255]=code
		count:+1
	End Method

	Rem
	bbdoc: Records a mouse button transition.
	param: button Button number starting at one.
	param: down True for a press.
	End Rem
	Method SetButton(button:Int,down:Int)
		If button<1 Or button>buttons.Length Then Return
		If down And Not buttons[button-1] Then clicks[button-1]:+1
		buttons[button-1]=down<>0
	End Method

	Rem
	bbdoc: Sets the pointer position in the coordinate system used by the game.
	param: x Horizontal position.
	param: y Vertical position.
	End Rem
	Method SetPointer(x:Double,y:Double)
		pending[0]:+Int(x)-Int(position[0])
		pending[1]:+Int(y)-Int(position[1])
		position[0]=x
		position[1]=y
	End Method

	Rem
	bbdoc: Accumulates relative motion without changing the absolute pointer position.
	param: dx Horizontal movement in game units.
	param: dy Vertical movement in game units.
	End Rem
	Method AddMotion(dx:Double,dy:Double)
		pending[0]:+dx
		pending[1]:+dy
	End Method

	Rem
	bbdoc: Adds vertical wheel movement, retaining fractional steps between reads.
	param: steps Positive for movement away from the user.
	End Rem
	Method AddWheel(steps:Double)
		position[2]:+steps
		pending[2]:+steps
	End Method

	Rem
	bbdoc: Clears hits and queued characters.
	param: resetStates Also release held keys when True.
	End Rem
	Method FlushKeys(resetStates:Int=True)
		head=0
		count=0
		MemClear(Varptr presses[0],Size_T(presses.Length*SizeOf(presses[0])))
		If resetStates Then MemClear(Varptr keys[0],Size_T(keys.Length))
	End Method

	Rem
	bbdoc: Clears button and wheel state while preserving the absolute pointer position.
	param: discardMotion Also discard unread pointer movement, for example on focus loss.
	End Rem
	Method FlushMouse(discardMotion:Int=False)
		MemClear(Varptr buttons[0],Size_T(buttons.Length))
		MemClear(Varptr clicks[0],Size_T(clicks.Length*SizeOf(clicks[0])))
		position[2]=0
		pending[2]=0
		If discardMotion Then FlushMotion()
	End Method

	Rem
	bbdoc: Discards unread X and Y movement when switching pointer modes.
	End Rem
	Method FlushMotion()
		pending[0]=0
		pending[1]=0
	End Method

	Rem
	bbdoc: Checks a held key.
	param: key BlitzMax key code.
	returns: True while held.
	End Rem
	Method KeyDown:Int(key:Int)
		Return UInt(key)<256 And keys[key]
	End Method

	Rem
	bbdoc: Reads and clears a key's hit counter.
	param: key BlitzMax key code.
	returns: Presses since the last read.
	End Rem
	Method KeyHit:Int(key:Int)
		If UInt(key)>=256 Then Return 0
		Local n:Int=presses[key]
		presses[key]=0
		Return n
	End Method

	Rem
	bbdoc: Checks a held mouse button.
	param: button Button number starting at one.
	returns: True while held.
	End Rem
	Method MouseDown:Int(button:Int)
		Return button>0 And button<=buttons.Length And buttons[button-1]
	End Method

	Rem
	bbdoc: Reads and clears a mouse button's hit counter.
	param: button Button number starting at one.
	returns: Presses since the last read.
	End Rem
	Method MouseHit:Int(button:Int)
		If button<1 Or button>buttons.Length Then Return 0
		Local n:Int=clicks[button-1]
		clicks[button-1]=0
		Return n
	End Method

	Internal
	Method ReadChar:Int()
		If Not count Then Return 0
		Local code:Int=chars[head]
		head=(head+1) & 255
		count:-1
		Return code
	End Method

	Method Axis:Int(index:Int)
		Return Int(position[index])
	End Method

	Method Speed:Int(index:Int)
		Local delta:Int=Int(pending[index])
		pending[index]:-delta
		Return delta
	End Method
End Type

Private
?Threaded
Global inputSlot:TThreadData=TThreadData.Create()
?Not Threaded
Global singleThreadInput:TPolledInputContext
?
Global systemInput:TPolledInputContext=New TPolledInputContext
Public

Rem
bbdoc: Selects the input state used by polling functions on this thread.
param: context Host-supplied input, or Null for normal system polling.
returns: The previous context. Restore it in a Finally block to support nesting.
about: The host continues to own event delivery. Blocking waits are unavailable
inside a supplied context. Application lifecycle flags always refer to the application.
End Rem
Function SetPolledInputContext:TPolledInputContext(context:TPolledInputContext)
	Local previous:TPolledInputContext=GetPolledInputContext()
	?Threaded
	If Not inputSlot Then Throw "No thread data slot for scoped polling"
	inputSlot.SetValue(context)
	?Not Threaded
	singleThreadInput=context
	?
	Return previous
End Function

Rem
bbdoc: Gets the current thread's polling context.
returns: The host-supplied context, or Null for normal system polling.
End Rem
Function GetPolledInputContext:TPolledInputContext()
	?Threaded
	If inputSlot Then Return TPolledInputContext(inputSlot.GetValue())
	Return Null
	?Not Threaded
	Return singleThreadInput
	?
End Function
