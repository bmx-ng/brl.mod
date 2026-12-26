
SuperStrict

Rem
bbdoc: Streams/Text streams
about:
The Text Stream module allows you to load and save text in a number
of formats: LATIN1, UTF8 and UTF16.

The LATIN1 format uses a single byte to represent each character, and 
is therefore only capable of manipulating 256 distinct character values.

The UTF8 and UTF16 formats are capable of manipulating up to 1114112
character values, but will generally use greater storage space. In addition,
many text processing applications are unable to handle UTF8 and UTF16 files.
End Rem
Module BRL.TextStream

ModuleInfo "Version: 1.05"
ModuleInfo "Author: Mark Sibly"
ModuleInfo "License: zlib/libpng"
ModuleInfo "Copyright: Blitz Research Ltd"
ModuleInfo "Modserver: BRL"

ModuleInfo "History: 1.05"
ModuleInfo "History: UCS-2 surrogate pairs."
ModuleInfo "History: 1.04"
ModuleInfo "History: Module is now SuperStrict"
ModuleInfo "History: 1.03 Release"
ModuleInfo "History: Modified LoadText to handle stream URLs"
ModuleInfo "History: 1.02 Release"
ModuleInfo "History: Added LoadText, SaveText"
ModuleInfo "History: Fixed UTF16LE=4"
ModuleInfo "History: 1.01 Release"
ModuleInfo "History: 1.00 Release"
ModuleInfo "History: Added TextStream module"

Import BRL.Stream

Enum ETextStreamFormat
	LATIN1
	UTF8
	UTF16BE
	UTF16LE
End Enum

Type TTextStream Extends TStreamWrapper

	' deprecated
	Const LATIN1:Int = 1
	Const UTF8:Int = 2
	Const UTF16BE:Int = 3
	Const UTF16LE:Int = 4

	'***** PUBLIC *****

	Method Read:Long( buf:Byte Ptr,count:Long ) Override
		For Local i:Long=0 Until count
			If _bufcount=32 _FlushRead
			Local hi:Int=_ReadByte()
			Local lo:Int=_ReadByte()
			hi:-48;If hi>9 hi:-7
			lo:-48;If lo>9 lo:-7
			buf[i]=hi Shl 4 | lo
			_bufcount:+1
		Next
		Return count
	End Method
	
	Method Write:Long( buf:Byte Ptr,count:Long ) Override
		For Local i:Long=0 Until count
			Local hi:Int=buf[i] Shr 4
			Local lo:Int=buf[i] & $f
			hi:+48;If hi>57 hi:+7
			lo:+48;If lo>57 lo:+7
			_WriteByte hi
			_WriteByte lo
			_bufcount:+1
			If _bufcount=32 _FlushWrite
		Next
		Return count
	End Method
	
	Method ReadByte:Int() Override
		_FlushRead
		Return Int( ReadLine() )
	End Method
	
	Method WriteByte( n:Int ) Override
		_FlushWrite
		WriteLine n
	End Method
	
	Method ReadShort:Int() Override
		_FlushRead
		Return Int( ReadLine() )
	End Method
	
	Method WriteShort( n:Int ) Override
		_FlushWrite
		WriteLine n
	End Method
	
	Method ReadInt:Int() Override
		_FlushRead
		Return Int( ReadLine() )
	End Method
	
	Method WriteInt( n:Int ) Override
		_FlushWrite
		WriteLine n
	End Method
	
	Method ReadLong:Long() Override
		_FlushRead
		Return Long( ReadLine() )
	End Method
	
	Method WriteLong( n:Long ) Override
		_FlushWrite
		WriteLine n
	End Method
	
	Method ReadFloat:Float() Override
		_FlushRead
		Return Float( ReadLine() )
	End Method
	
	Method WriteFloat( n:Float ) Override
		_FlushWrite
		WriteLine n
	End Method
	
	Method ReadDouble:Double() Override
		_FlushRead
		Return Double( ReadLine() )
	End Method
	
	Method WriteDouble( n:Double ) Override
		_FlushWrite
		WriteLine n
	End Method
	
	Method ReadLine:String() Override
		_FlushRead
		Local buf:Short[1024],i:Int
		While _carried Or Not Eof()
			Local n:Int=ReadChar()
			If n=0 Exit
			If n=10 Exit
			If n=13 Continue
			If buf.length=i buf=buf[..i+1024]
			buf[i]=n
			i:+1
		Wend
		Return String.FromShorts(buf,i)
	End Method
	
	Method ReadFile:String()
		_FlushRead
		Local buf:Short[1024],i:Int
		While _carried Or Not Eof()
			Local n:Int=ReadChar()
			If buf.length=i buf=buf[..i+1024]
			buf[i]=n
			i:+1
		Wend
		Return String.FromShorts( buf,i )
	End Method
	
	Method WriteLine:Int( str:String ) Override
		_FlushWrite
		WriteString str
		WriteString "~r~n"
	End Method
	
	Method ReadString:String( length:Int ) Override
		_FlushRead
		Local buf:Short[length]
		For Local i:Int=0 Until length
			buf[i]=ReadChar()
		Next
		Return String.FromShorts(buf,length)
	End Method
	
	Method WriteString( str:String ) Override
		_FlushWrite
		If Not str.Length Then Return

		' Custom text streams may override WriteChar or _WriteByte. Only the
		' factory opts its own plain TTextStream instances into bulk encoding.
		If Not _bulkWrite Then
			For Local index:Int = 0 Until str.Length
				WriteChar str[index]
			Next
			Return
		End If

		' Keep temporary storage bounded, even for a whole file. WriteBytes
		' retries short writes on the underlying stream (our Write emits hex).
		Const capacity:Int = 256
		Local StaticArray buf:Byte[capacity]
		Local i:Int
		If _carried Then
			WriteChar str[0]
			i = 1
		End If
		While i < str.Length
			Local n:Int
			Select _encoding
			Case ETextStreamFormat.LATIN1
				n = Min(capacity, str.Length - i)
				For Local j:Int = 0 Until n
					buf[j] = str[i + j]
				Next
				i :+ n
			Case ETextStreamFormat.UTF16BE, ETextStreamFormat.UTF16LE
				Local lo:Int = Int(_encoding = ETextStreamFormat.UTF16BE)
				Local hi:Int = 1 - lo
				Local count:Int = Min(capacity / 2, str.Length - i)
				For Local j:Int = 0 Until count
					Local c:Int = str[i + j]
					buf[j * 2 + lo] = c
					buf[j * 2 + hi] = c Shr 8
				Next
				i :+ count
				n = count * 2
			Case ETextStreamFormat.UTF8
				' Leave enough room for a complete four-byte sequence.
				While i < str.Length And n <= capacity - 4
					Local c:Int = str[i]
					i :+ 1
					If c < 128 Then
						buf[n] = c
						n :+ 1
					Else If c < 2048 Then
						buf[n] = (c Shr 6) | $c0
						buf[n + 1] = (c & $3f) | $80
						n :+ 2
					Else If c < $d800 Or c > $dbff Then
						buf[n] = (c Shr 12) | $e0
						buf[n + 1] = ((c Shr 6) & $3f) | $80
						buf[n + 2] = (c & $3f) | $80
						n :+ 3
					Else
						If i = str.Length Then
							If n Then _stream.WriteBytes(buf, n)
							_carried = c
							Return
						End If
						c = ((c - $d800) Shl 10) + (str[i] - $dc00) + $10000
						i :+ 1
						buf[n] = (c Shr 18) | $f0
						buf[n + 1] = ((c Shr 12) & $3f) | $80
						buf[n + 2] = ((c Shr 6) & $3f) | $80
						buf[n + 3] = (c & $3f) | $80
						n :+ 4
					End If
				Wend
			Default
				Return
			End Select
			If n Then _stream.WriteBytes(buf, n)
		Wend
	End Method

	Method ReadChar:Int()
		Local c:Int
		If _carried Then
			c = _carried
			_carried = 0
			Return c
		End If
		
		c = _ReadByte()
		Select _encoding
		Case ETextStreamFormat.LATIN1
			Return c
		Case ETextStreamFormat.UTF8
			If c<128 Return c
			Local d:Int=_ReadByte() & $3f
			If c<224 Return ((c & 31) Shl 6) | d
			Local e:Int=_ReadByte() & $3f
			If c<240 Return ((c & 15) Shl 12) | (d Shl 6) | e
			Local f:Int = _ReadByte() & $3f
			Local v:Int = ((c & 7) Shl 18) | (d Shl 12) | (e Shl 6) | f
			If v & $ffff0000 Then
				v :- $10000
				d = ((v Shr 10) & $7ffff) + $d800
				e = (v & $3ff) + $dc00
				_carried = e
				Return d
			Else
				Return v
			End If
		Case ETextStreamFormat.UTF16BE
			Local d:Int=_ReadByte()
			Return c Shl 8 | d
		Case ETextStreamFormat.UTF16LE
			Local d:Int=_ReadByte()
			Return d Shl 8 | c
		End Select
	End Method
	
	Method WriteChar( char:Int )
		If _carried Then
			Local c:Int = ((_carried - $d800) Shl 10) + (char - $dc00) + $10000
			_WriteByte (c Shr 18) | $f0
			_WriteByte ((c Shr 12) & $3f) | $80
			_WriteByte ((c Shr 6) & $3f) | $80
			_WriteByte (c & $3f) | $80
			_carried = 0
			Return
		End If
	
		Assert char>=0 And char<=$ffff
		Select _encoding
		Case ETextStreamFormat.LATIN1
			_WriteByte char
		Case ETextStreamFormat.UTF8
			If char<128
				_WriteByte char
			Else If char<2048
				_WriteByte char/64 | 192
				_WriteByte char Mod 64 | 128
			Else If char < $d800 Or char > $dbff
				_WriteByte char/4096 | 224
				_WriteByte char/64 Mod 64 | 128
				_WriteByte char Mod 64 | 128
			Else
				_carried = char
				Return
			EndIf
		Case ETextStreamFormat.UTF16BE
			_WriteByte char Shr 8
			_WriteByte char
		Case ETextStreamFormat.UTF16LE
			_WriteByte char
			_WriteByte char Shr 8
		End Select
	End Method

	Function Create:TTextStream( stream:TStream,encoding:Int )
		Local enc:ETextStreamFormat
		Select encoding
			Case LATIN1
				enc = ETextStreamFormat.LATIN1
			Case UTF8
				enc = ETextStreamFormat.UTF8
			Case UTF16BE
				enc = ETextStreamFormat.UTF16BE
			Case UTF16LE
				enc = ETextStreamFormat.UTF16LE
		End Select
		Return Create(stream, enc)
	End Function
	
	Function Create:TTextStream( stream:TStream,encoding:ETextStreamFormat )
		Local t:TTextStream=New TTextStream
		t._encoding=encoding
		t._bulkWrite=True
		t.SetStream stream
		Return t
	End Function

	'***** PRIVATE *****
	
	Method _ReadByte:Int()
		Return Super.ReadByte()
	End Method
	
	Method _WriteByte( n:Int )
		Super.WriteByte n
	End Method
	
	Method _FlushRead()
		If Not _bufcount Return
		Local n:Int=_ReadByte()
		If n=13 n=_ReadByte()
		If n<>10 Throw "Malformed line terminator"
		_bufcount=0
	End Method
	
	Method _FlushWrite()
		If Not _bufcount Return
		_WriteByte 13
		_WriteByte 10
		_bufcount=0
	End Method
	
	Field _encoding:ETextStreamFormat
	Field _bufcount:Int
	Field _carried:Int
	Field _bulkWrite:Int
	
End Type
	
Type TTextStreamFactory Extends TStreamFactory

	Method CreateStream:TStream( url:Object,proto:String,path:String,readable:Int,writeMode:Int ) Override
		Local encoding:ETextStreamFormat
		Select proto
		Case "latin1"
			encoding=ETextStreamFormat.LATIN1
		Case "utf8"
			encoding=ETextStreamFormat.UTF8
		Case "utf16be"
			encoding=ETextStreamFormat.UTF16BE
		Case "utf16le"
			encoding=ETextStreamFormat.UTF16LE
		End Select
		If Not encoding Return Null
		Local stream:TStream=OpenStream( path,readable,writeMode )
		If stream Return TTextStream.Create( stream,encoding )
	End Method
End Type

New TTextStreamFactory

Rem
bbdoc: Load text from a stream
returns: A string containing the text
about:
#LoadText loads LATIN1, UTF8 or UTF16 text from @url.

The first bytes read from the stream control the format of the text:
[ &$fe $ff | Text is big endian UTF16
* &$ff $fe | Text is little endian UTF16
* &$ef $bb $bf | Text is UTF8
]

If the first bytes don't match any of the above values, the stream
is assumed to contain LATIN1 text. Additionally, when @checkForUTF8 is enabled, the
stream will be tested for UTF8 compatibility, and loaded as such as appropriate.

A #TStreamReadException is thrown if not all bytes could be read.
End Rem
Function LoadText:String( url:Object, checkForUTF8:Int = True )

	Local stream:TStream=ReadStream( url )
	If Not stream Throw New TStreamReadException

	Local format:ETextStreamFormat
	Local size:Int,c:Int,d:Int,e:Int

	If Not stream.Eof()
		c=stream.ReadByte()
		size:+1
		If Not stream.Eof()
			d=stream.ReadByte()
			size:+1
			If c=$fe And d=$ff
				format=ETextStreamFormat.UTF16BE
			Else If c=$ff And d=$fe
				format=ETextStreamFormat.UTF16LE
			Else If c=$ef And d=$bb
				If Not stream.Eof()
					e=stream.ReadByte()
					size:+1
					If e=$bf format=ETextStreamFormat.UTF8
				EndIf
			EndIf
		EndIf
	EndIf

	If Not format
		Local data:Byte[1024]
		data[0]=c;data[1]=d;data[2]=e
		While Not stream.Eof()
			If size=data.length-1 data=data[..size*2]
			size:+stream.Read( (Byte Ptr data)+size,data.length-size-1 )
		Wend
		stream.Close
		If checkForUTF8 And IsProbablyUTF8(data, size) Then
			Return String.FromUTF8Bytes(data, size)
		Else
			Return String.FromBytes( data,size )
		End If
	EndIf
	
	Local textStream:TTextStream=TTextStream.Create( stream,format )
	Local str:String=textStream.ReadFile()
	textStream.Close
	stream.Close
	Return str

End Function

Rem
bbdoc: Save text to a stream
about:
#SaveText saves the characters in @str to @url.

With no format specified, #SaveText writes LATIN1 if every character fits in a byte.
Otherwise it writes UTF16 in the platform's byte order with a byte order mark.

A #TStreamWriteException is thrown if not all bytes could be written.
End Rem
Function SaveText:Int( str:String,url:Object )
	If IsLatin1(str) Then
		SaveString str,url
		Return True
	End If
?BigEndian
	Return SaveText(str, url, ETextStreamFormat.UTF16BE)
?LittleEndian
	Return SaveText(str, url, ETextStreamFormat.UTF16LE)
?
End Function

Rem
bbdoc: Save text using a specified encoding
about:
@format selects LATIN1, UTF8, UTF16BE or UTF16LE. UTF8 and UTF16 include a byte
order mark unless @withBOM is False. LATIN1 never includes a byte order mark.

A #TStreamWriteException is thrown if the text cannot be written. For explicit
LATIN1, characters above 255 cause this exception before the destination is opened.
End Rem
Function SaveText:Int( str:String,url:Object, format:ETextStreamFormat, withBOM:Int = True )
	If format = ETextStreamFormat.LATIN1 Then
		If Not IsLatin1(str) Then Throw New TStreamWriteException
		SaveString str,url
		Return True
	End If

	Local stream:TStream=WriteStream( url )
	If Not stream Throw New TStreamWriteException
	
	If withBOM Then
		Select format
		Case ETextStreamFormat.UTF8
			stream.WriteByte $ef
			stream.WriteByte $bb
			stream.WriteByte $bf
		Case ETextStreamFormat.UTF16BE
			stream.WriteByte $fe
			stream.WriteByte $ff
		Case ETextStreamFormat.UTF16LE
			stream.WriteByte $ff
			stream.WriteByte $fe
		End Select
	End If
	
	Local textStream:TTextStream=TTextStream.Create( stream,format )
	textStream.WriteString str
	textStream.Close
	stream.Close
	Return True

End Function

Private
Function IsLatin1:Int(str:String)
	For Local i:Int = 0 Until str.Length
		If str[i] > 255 Then Return False
	Next
	Return True
End Function

Function IsProbablyUTF8:Int(data:Byte Ptr, size:Int)
	Local count:Int
	Local buf:Byte[6]
	Local encodeBuf:Byte[6]

	For Local i:Int = 0 Until size
		Local c:Int = data[i]
		
		If c < $80 Or (c & $c0) <> $80 Then
			
			If count > 0 Then
				Local char:Int = Decode(buf, count)
				If char = -1 Then
					Return False
				End If

				Local encodedCount:Int = Encode(char, encodeBuf, count)

				If count <> encodedCount Then
					Return False
				End If
				
				For Local n:Int = 0 Until count
					If buf[n] <> encodeBuf[n] Then
						Return False
					End If
				Next
			End If
			
			count = 0
			
			If c >= $80 Then
				buf[count] = c
				count :+ 1
			End If
		Else
			If count = 6 Then
				Return False
			End If
			buf[count] = c
			count :+ 1
		End If
	Next

	If count Then
		' If there was no new-line or non-multi-byte-character at the 
		' end of the buffer then count will be > 0. So we also have to
		' check if we can decode the remaining buffer content.
		If Decode(buf, count) = -1 Then Return False
	End If
	
	Return True
End Function

Function Decode:Int(buf:Byte Ptr, count:Int)
	If count <= 0 Then
		Return -1
	End If
	
	If count = 1 Then
		If buf[0] >= $80 Then
			Return -1
		Else
			Return buf[0]
		End If
	End If
	
	Local bits:Int = 0
	Local c:Int = buf[0]
	
	While c & $80 = $80
		bits :+ 1
		c :Shl 1
	Wend
	
	If bits <> count Then
		Return -1
	End If
	
	Local v:Int = buf[0] & ($ff Shr bits)
	For Local i:Int = 1 Until count
		If buf[i] & $c0 <> $80 Then
			Return -1
		End If
		v = (v Shl 6) | (buf[i] & $3f)
	Next
	
	If v >= $d800 And v <= $dfff Then
		Return -1
	End If
	
	If v = $fffe Or v = $ffff Then
		Return -1
	End If
	
	Return v
End Function

Function Encode:Int(char:Int, buf:Byte Ptr, count:Int)
	If char<128
		buf[0] = char
		Return 1
	Else If char<2048
		If count <> 2 Then
			Return -1
		End If
		buf[0] = char/64 | 192
		buf[1] = char Mod 64 | 128
		Return 2
	Else If char < $10000
		If count <> 3 Then
			Return -1
		End If
		buf[0] = char/4096 | 224
		buf[1] = char/64 Mod 64 | 128
		buf[2] = char Mod 64 | 128
		Return 3
	Else
		If count <> 4 Then
			Return -1
		End If
		buf[0] = (char Shr 18) | $f0
		buf[1] = ((char Shr 12) & $3f) | $80
		buf[2] = ((char Shr 6) & $3f) | $80
		buf[3] = (char & $3f) | $80
		Return 4
	End If
End Function
