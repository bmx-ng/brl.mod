
SuperStrict

Rem
bbdoc: Streams/Bank streams
End Rem
Module BRL.BankStream

ModuleInfo "Version: 1.02"
ModuleInfo "Author: Mark Sibly"
ModuleInfo "License: zlib/libpng"
ModuleInfo "Copyright: Blitz Research Ltd"
ModuleInfo "Modserver: BRL"

ModuleInfo "History: 1.02"
ModuleInfo "History: Made SuperStrict."
ModuleInfo "History: 1.01"
ModuleInfo "History: Added TBankStreamFactory"

Import BRL.Bank
Import BRL.Stream

Rem
bbdoc: BankStream Object
End Rem
Type TBankStream Extends TStream

	Field _pos:Long,_bank:TBank

	Method Pos:Long() Override
		Return _pos
	End Method

	Method Size:Long() Override
		Return _bank.Size()
	End Method

	Method Seek:Long( pos:Long, whence:Int = SEEK_SET_ ) Override
		Local size:Long=Long(_bank.Size()),base:Long
		If size<0 Return -1
		Select whence
			Case SEEK_SET_
				base=0
			Case SEEK_CUR_
				base=_pos
			Case SEEK_END_
				base=size
			Default
				Return -1
		End Select
		If base<0 base=0 Else If base>size base=size
		If pos < -base Then
			pos=0
		Else If pos>size-base Then
			pos=size
		Else
			pos=base+pos
		End If
		_pos=pos
		Return _pos
	End Method
	
	Method Read:Long( buf:Byte Ptr,count:Long ) Override
		Local size:Size_T=_bank.Size()
		If count<=0 Or _pos<0 Or ULong(_pos)>=ULong(size) Return 0
		If ULong(count)>ULong(size)-ULong(_pos) count=Long(ULong(size)-ULong(_pos))
		MemCopy buf,_bank.Buf()+_pos,Size_T(count)
		_pos:+count
		Return count
	End Method

	Method Write:Long( buf:Byte Ptr,count:Long ) Override
		If count<=0 Or _pos<0 Or ULong(_pos)>ULong(_bank.Size()) Return 0
		If count>$7fffffffffffffff:Long-_pos Return 0
		Local endPos:Long=_pos+count
		If ULong(endPos)>ULong(Size_T(-1)) Return 0
		If ULong(endPos)>ULong(_bank.Size()) _bank.Resize Size_T(endPos)
		MemCopy _bank.Buf()+_pos,buf,Size_T(count)
		_pos:+count
		Return count
	End Method

	Rem
	bbdoc: Create a bank stream
	returns: A bank stream object
	about:
	A bank stream allows you to read data into or out of a bank. A bank stream extends a stream so
	can be used in place of a stream.
	end rem
	Function Create:TBankStream( bank:TBank )
		Local stream:TBankStream=New TBankStream
		stream._bank=bank
		Return stream
	End Function
	
End Type

Rem
bbdoc: Create a bank stream
returns: A bank stream object
about:
A bank stream allows you to read data into or out of a bank. A bank stream extends a stream so
can be used in place of a stream.
end rem
Function CreateBankStream:TBankStream( bank:TBank )
	If Not bank bank=TBank.Create(0)
	Return TBankStream.Create( bank )
End Function

Type TBankStreamFactory Extends TStreamFactory

	Method CreateStream:TBankStream( url:Object,proto:String,path:String,readable:Int,writeMode:Int ) Override
		Local bank:TBank=TBank(url)
		If bank Return CreateBankStream( bank )
	End Method
	
End Type

New TBankStreamFactory
