SuperStrict
Framework BRL.Stream

' Compare UTF-16 code units directly, independently of console and text encodings.
Local output:TStream = WriteStream("appargs.bin")
output.WriteInt(AppArgs.Length)
For Local arg:String = EachIn AppArgs
	output.WriteInt(arg.Length)
	For Local i:Int = 0 Until arg.Length
		output.WriteShort(arg[i])
	Next
Next
output.Close()
