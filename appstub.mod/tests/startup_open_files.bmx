SuperStrict

Framework BRL.StandardIO
Import BRL.FileSystem
Import "startup_open_files.m"

Extern "C"
	Function WaitForOpenFile:Int()
End Extern

Local waitForDocument:Int
For Local index:Int = 1 Until AppArgs.Length
	Local argument:String = AppArgs[index]
	If argument = "--wait-for-document" Then waitForDocument = True
	If argument.EndsWith(".txt") And FileType(argument) <> FILETYPE_FILE Then
		RuntimeError "Cannot open startup path " + argument
	End If
	Print "arg " + argument
Next

If waitForDocument And Not WaitForOpenFile() Then RuntimeError "Timed out waiting for an open-file request"
