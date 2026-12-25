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
