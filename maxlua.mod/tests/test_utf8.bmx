SuperStrict
Framework BRL.StandardIO
Import BRL.MaxLua

Type TReceiver
	Field text:String

	Method Echo:String(value:String)
		text = value
		Return value
	End Method
End Type

Function CheckBytes()
	Local script:TLuaObject = TLuaObject.Create(TLuaClass.Create("function echo(s) return s end"), Null)
	Local bytes:String = Chr(195) + Chr(169) + Chr(0) + Chr(255)
	If String(script.Invoke("echo", [bytes])) <> bytes Then Throw "MaxLua changed legacy bytes"
End Function

CheckBytes()
LuaSetUTF8(True)
Local receiver:TReceiver = New TReceiver
LuaRegisterObject(receiver, "receiver")
Local script:TLuaObject = TLuaObject.Create(TLuaClass.Create("function call(s, suffix) receiver.text = s .. suffix return receiver.Echo(receiver.text .. '目录') end"), Null)
Local path:String = "новый 1/" + Chr(0) + "🚀"
Local suffix:String = "/файл"
Local args:Object[] = [Object(path), Object(suffix)]
Local actual:String = String(script.Invoke("call", args))
If actual <> path + suffix + "目录" Or receiver.text <> actual Then Throw "MaxLua UTF-8 round trip failed"
LuaDeregisterObject("receiver")
LuaSetUTF8(False)
CheckBytes()
Print "MaxLua UTF-8 passed"
