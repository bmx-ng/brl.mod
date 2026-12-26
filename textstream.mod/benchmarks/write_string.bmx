SuperStrict
Framework BRL.StandardIO
Import BRL.BankStream
Import BRL.TextStream

' Build in release mode. Rewind the same preallocated bank after each write
' so the timing includes stream dispatch but excludes bank resizing and disk IO.
Function Measure:Double(stream:TTextStream, bankStream:TBankStream, text:String, scalar:Int)
	Local iterations:Int = 32
	Repeat
		Local start:Int = MilliSecs()
		For Local i:Int = 0 Until iterations
			bankStream.Seek(0)
			If scalar Then
				For Local j:Int = 0 Until text.Length
					stream.WriteChar(text[j])
				Next
			Else
				stream.WriteString(text)
			End If
		Next
		Local elapsed:Int = MilliSecs() - start
		If elapsed >= 100 Then Return Double(elapsed) * 1000000 / iterations
		iterations :* 2
	Forever
End Function

Function Bench(label:String, encoding:ETextStreamFormat, text:String)
	Local bank:TBank = CreateBank(text.Length * 4)
	Local target:TBankStream = TBankStream.Create(bank)
	Local stream:TTextStream = TTextStream.Create(target, encoding)
	Local scalar:Double = Measure(stream, target, text, True)
	Local bulk:Double = Measure(stream, target, text, False)
	Print label + "  " + Int(scalar + 0.5) + "  " + Int(bulk + 0.5) + "  " + (Int(scalar * 10 / bulk + 0.5) / 10.0)
End Function

Local mixed:String = "Hello Привет 東京 " + Chr($d83d) + Chr($de80)
For Local i:Int = 0 Until 8
	mixed :+ mixed
Next
Print "Case  WriteChar loop (ns)  WriteString (ns)  Speedup"
Bench("UTF8 CRLF", ETextStreamFormat.UTF8, "~r~n")
Bench("UTF8 ASCII", ETextStreamFormat.UTF8, "Hello world")
Bench("UTF8 Cyrillic", ETextStreamFormat.UTF8, "Привет мир")
Bench("UTF8 mixed", ETextStreamFormat.UTF8, mixed)
Bench("Latin1", ETextStreamFormat.LATIN1, "café"[..4096])
Bench("UTF16LE", ETextStreamFormat.UTF16LE, mixed)
Bench("UTF16BE", ETextStreamFormat.UTF16BE, mixed)
