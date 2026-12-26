SuperStrict
Framework BRL.StandardIO

Print "Привет мир"
ErrPrint "Ошибка"
WriteStdout "Москва~n"
WriteStderr "Киев~n"
StandardIOStream.WriteString "Чай"
StandardIOStream.Flush()
StandardErrIOStream.WriteString "Ёж"
StandardErrIOStream.Flush()

' Print must still respect application-defined streams.
Type TCapture Extends TStream
	Field line:String
	Method WriteLine:Int(text:String) Override
		line = text
		Return True
	End Method
End Type

Local capture:TCapture = New TCapture
Local saved:TStream = StandardIOStream
StandardIOStream = capture
Print "Перехват"
StandardIOStream = saved
If capture.line <> "Перехват" Then Throw "Custom stream bypassed"

If AppArgs.Length > 1 Then
	' Cross the native chunk boundary and place a surrogate pair across it.
	Local pad:String = " "
	For Local i:Int = 1 To 14
		pad :+ pad
	Next
	WriteStdout pad[..16383] + "🚀" + "~rКонец"
End If
