
Strict

Rem
bbdoc: Audio/OGG loader
about:
The OGG loader module provides the ability to load OGG format #{audio samples}.
End Rem
Module BRL.OGGLoader

ModuleInfo "Version: 1.04"
ModuleInfo "Author: Simon Armstrong"
ModuleInfo "License: zlib/libpng"
ModuleInfo "Copyright: Blitz Research Ltd"
ModuleInfo "Modserver: BRL"

ModuleInfo "History: 1.04 Release"
ModuleInfo "History: Moved SaveOgg to module axe.saveogg"
ModuleInfo "History: 1.03 Release"
ModuleInfo "History: Added Function SaveOgg"
ModuleInfo "History: 1.02 Release"
ModuleInfo "History: Fixed reading past end of stream with some short files"

Import Pub.OggVorbis
Import BRL.AudioSample

Private

Function readfunc( buf@Ptr,size,nmemb,src:Object )
	Local bytes:Long=TStream(src).Read(buf,size*nmemb)
	Return bytes/size
End Function

Function seekfunc( src_obj:Object,offset:Long,whence )
	Local src:TStream=TStream(src_obj)
	Return src.Seek(offset, whence)
End Function

Function closefunc( src:Object )
End Function

?emscripten
Function tellfunc:Int( src:Object )
?Not emscripten
Function tellfunc:Long( src:Object )
?
	Return TStream(src).Pos()
End Function

Type TAudioSampleLoaderOGG Extends TAudioSampleLoader

	Method LoadAudioSample:TAudioSample( stream:TStream ) Override

		Local samples,channels,freq
		Local ogg:Byte Ptr=Decode_Ogg(stream,readfunc,seekfunc,closefunc,tellfunc,samples,channels,freq)
	
		If Not ogg Return
		If (channels<>1 And channels<>2) Or samples<=0 Or freq<=0
			Read_Ogg( ogg,Null,0 )
			Return
		EndIf
		Local size:Long=Long(samples)*2*channels
		If size>$7fffffff
			Read_Ogg( ogg,Null,0 )
			Return
		EndIf

		Local format
?BigEndian
		If channels=1 format=SF_MONO16BE Else format=SF_STEREO16BE
?LittleEndian
		If channels=1 format=SF_MONO16LE Else format=SF_STEREO16LE
?
		Local sample:TAudioSample=TAudioSample.Create( samples,freq,format )
		If Not sample
			Read_Ogg( ogg,Null,0 )
			Return
		EndIf
		If size>sample.capacity Or Not sample.samples
			Read_Ogg( ogg,Null,0 )
			Return
		EndIf

		'negative amounts indicate an error, 0 = EOF, >0 = amount of bytes
		Local bytesRead:Int = Read_Ogg( ogg,sample.samples,Int(size) )
		Read_Ogg( ogg,Null,0 )
		If bytesRead <> size Return

		Return sample

	End Method

End Type

AddAudioSampleLoader New TAudioSampleLoaderOGG
