SuperStrict
Framework BRL.StandardIO
Import BRL.BankStream
Import BRL.MaxUnit
Import BRL.TextStream

New TTestSuite.Run()

Type TSaveTextTest Extends TTest
	Method CheckBytes(bank:TBank, expected:Int[])
		AssertEquals(expected.Length, Int(bank.Size()))
		For Local i:Int = 0 Until expected.Length
			AssertEquals(expected[i], bank.PeekByte(i), "Byte " + i)
		Next
	End Method

	Method DefaultLatin1() { test }
		Local bank:TBank = CreateBank()
		Local text:String = "A" + Chr($e9) + Chr($ff)
		AssertTrue(SaveText(text, bank))
		CheckBytes(bank, [$41, $e9, $ff])
		AssertEquals(text, LoadText(bank))
	End Method

	Method DefaultEmpty() { test }
		Local bank:TBank = CreateBank()
		AssertTrue(SaveText("", bank))
		AssertEquals(0, Int(bank.Size()))
		AssertEquals("", LoadText(bank))
	End Method

	Method DefaultUnicodeBoundary() { test }
		Local bank:TBank = CreateBank()
		Local text:String = Chr($ff) + Chr($100)
		AssertTrue(SaveText(text, bank))
?BigEndian
		CheckBytes(bank, [$fe, $ff, 0, $ff, 1, 0])
?LittleEndian
		CheckBytes(bank, [$ff, $fe, $ff, 0, 0, 1])
?
		AssertEquals(text, LoadText(bank))
	End Method

	Method DefaultMultilingual() { test }
		Local bank:TBank = CreateBank()
		Local text:String = "Русский файл.txt~r~n東京 " + Chr($d83d) + Chr($de80)
		AssertTrue(SaveText(text, bank))
		AssertEquals(text, LoadText(bank))
	End Method

	Method ExplicitLatin1() { test }
		Local bank:TBank = CreateBank()
		AssertTrue(SaveText("A" + Chr($ff), bank, ETextStreamFormat.LATIN1))
		CheckBytes(bank, [$41, $ff])
	End Method

	Method RejectLossyLatin1BeforeWriting() { test }
		Local bank:TBank = CreateBank(1)
		bank.PokeByte(0, $42)
		Try
			SaveText("A" + Chr($100), bank, ETextStreamFormat.LATIN1)
		Catch ex:TStreamWriteException
			CheckBytes(bank, [$42])
			Return
		End Try
		Fail("Expected a write exception")
	End Method

	Method ExplicitUtf16BE() { test }
		Local bank:TBank = CreateBank()
		AssertTrue(SaveText("Я", bank, ETextStreamFormat.UTF16BE))
		CheckBytes(bank, [$fe, $ff, $04, $2f])
		AssertEquals("Я", LoadText(bank))
		bank = CreateBank()
		SaveText("Я", bank, ETextStreamFormat.UTF16BE, False)
		CheckBytes(bank, [$04, $2f])
	End Method

	Method ExplicitUtf16LE() { test }
		Local bank:TBank = CreateBank()
		AssertTrue(SaveText("Я", bank, ETextStreamFormat.UTF16LE))
		CheckBytes(bank, [$ff, $fe, $2f, $04])
		AssertEquals("Я", LoadText(bank))
		bank = CreateBank()
		SaveText("Я", bank, ETextStreamFormat.UTF16LE, False)
		CheckBytes(bank, [$2f, $04])
	End Method

	Method ExplicitUtf8() { test }
		For Local bom:Int = 0 To 1
			Local bank:TBank = CreateBank()
			AssertTrue(SaveText("Я", bank, ETextStreamFormat.UTF8, bom))
			If bom Then
				CheckBytes(bank, [$ef, $bb, $bf, $d0, $af])
			Else
				CheckBytes(bank, [$d0, $af])
			End If
			AssertEquals("Я", LoadText(bank))
		Next
	End Method

	Method Utf8EndingInSurrogatePair() { test }
		Local text:String = "Hello " + Chr($d83d) + Chr($de80)
		Local bank:TBank = CreateBank()
		SaveText(text, bank, ETextStreamFormat.UTF8)
		AssertEquals(text, LoadText(bank))
	End Method

	Method Utf8LineEndingInSurrogatePair() { test }
		Local text:String = "Hello " + Chr($d83d) + Chr($de80)
		Local bank:TBank = CreateBank()
		SaveText(text, bank, ETextStreamFormat.UTF8, False)
		Local stream:TTextStream = TTextStream.Create(CreateBankStream(bank), ETextStreamFormat.UTF8)
		AssertEquals(text, stream.ReadLine())
		stream.Close()
	End Method

	Method DefaultUnicodeAfterLongLatin1Prefix() { test }
		Local text:String = "a"[..2048] + Chr($410)
		Local bank:TBank = CreateBank()
		SaveText(text, bank)
		AssertEquals(text, LoadText(bank))
	End Method

	Method EmbeddedNull() { test }
		Local text:String = "abc" + Chr(0) + "def"
		Local bank:TBank = CreateBank()
		SaveText(text, bank)
		CheckBytes(bank, [97, 98, 99, 0, 100, 101, 102])
		AssertEquals(text, LoadText(bank))
	End Method
End Type

Type TShortWriter Extends TBankStream
	Field calls:Int
	Field limit:Int = 3
	Field stopAt:Long = -1

	Method Write:Long(buf:Byte Ptr, count:Long) Override
		calls :+ 1
		If stopAt >= 0 Then count = Min(count, stopAt - Pos())
		Return Super.Write(buf, Min(count, Long(limit)))
	End Method
End Type

Type TCustomTextWriter Extends TTextStream
	Field chars:String
	Method WriteChar(c:Int) Override
		chars :+ Chr(c)
	End Method
End Type

Type TWriteStringTest Extends TTest
	Method CustomCharacterWriter() { test }
		Local custom:TCustomTextWriter = New TCustomTextWriter
		custom.WriteLine("Привет")
		AssertEquals("Привет~r~n", custom.chars)
	End Method

	Method CompareEncoding(text:String, encoding:ETextStreamFormat)
		Local expected:TBank = CreateBank()
		Local actual:TBank = CreateBank()
		Local scalar:TTextStream = TTextStream.Create(CreateBankStream(expected), encoding)
		Local bulk:TTextStream = TTextStream.Create(CreateBankStream(actual), encoding)
		For Local i:Int = 0 Until text.Length
			scalar.WriteChar(text[i])
		Next
		bulk.WriteString(text)
		AssertEquals(Int(expected.Size()), Int(actual.Size()))
		If expected.Size() Then AssertEquals(String.FromBytes(expected.Buf(), Int(expected.Size())), String.FromBytes(actual.Buf(), Int(actual.Size())))
	End Method

	Method EncodingBoundaries() { test }
		Local pair:String = Chr($d83d) + Chr($de80)
		Local sample:String = Chr(0) + Chr(127) + Chr(128) + Chr(255) + Chr(256) + Chr($7ff) + Chr($800) + Chr($d7ff) + pair + Chr($e000) + Chr($ffff)
		For Local i:Int = 0 Until 8
			sample :+ sample
		Next
		For Local encoding:ETextStreamFormat = EachIn [ETextStreamFormat.LATIN1, ETextStreamFormat.UTF8, ETextStreamFormat.UTF16BE, ETextStreamFormat.UTF16LE]
			CompareEncoding("", encoding)
			CompareEncoding(sample, encoding)
			For Local size:Int = 248 To 260
				CompareEncoding("x"[..size] + pair + "Я東", encoding)
			Next
		Next
	End Method

	Method SurrogatesAcrossCalls() { test }
		Local bank:TBank = CreateBank()
		Local stream:TTextStream = TTextStream.Create(CreateBankStream(bank), ETextStreamFormat.UTF8)
		stream.WriteString("x" + Chr($d83d))
		stream.WriteString("")
		AssertEquals(1, Int(bank.Size()))
		stream.WriteString(Chr($de80) + Chr($d83d))
		stream.WriteChar($de80)
		stream.WriteChar($d83d)
		stream.WriteLine(Chr($de80))
		Local expected:String = "x🚀🚀🚀~r~n"
		AssertEquals(expected, String.FromUTF8Bytes(bank.Buf(), Int(bank.Size())))
	End Method

	Method RawBytesBeforeText() { test }
		Local bank:TBank = CreateBank()
		Local stream:TTextStream = TTextStream.Create(CreateBankStream(bank), ETextStreamFormat.UTF8)
		Local b:Byte = $ab
		stream.Write(Varptr b, 1)
		stream.WriteLine("abc")
		AssertEquals("AB~r~nabc~r~n", String.FromBytes(bank.Buf(), Int(bank.Size())))
	End Method

	Method ShortWrites() { test }
		Local bank:TBank = CreateBank()
		Local target:TShortWriter = New TShortWriter
		target._bank = bank
		Local stream:TTextStream = TTextStream.Create(target, ETextStreamFormat.UTF8)
		Local text:String = "Русский файл" + Chr(0) + "東京🚀"
		stream.WriteString(text)
		AssertEquals(text, String.FromUTF8Bytes(bank.Buf(), Int(bank.Size())))
		AssertTrue(target.calls > 1 And target.calls < Int(bank.Size()))
		target.limit = 1024
		target.calls = 0
		stream.WriteString("x"[..4096])
		AssertTrue(target.calls > 0 And target.calls <= 32)
	End Method

	Method FailedWrite() { test }
		Local target:TShortWriter = New TShortWriter
		target._bank = CreateBank()
		target.stopAt = 5
		Local stream:TTextStream = TTextStream.Create(target, ETextStreamFormat.UTF8)
		Try
			stream.WriteString("hello world")
		Catch ex:TStreamWriteException
			AssertEquals(5, Int(target.Pos()))
			Return
		End Try
		Fail("Expected a short write to raise TStreamWriteException")
	End Method
End Type
