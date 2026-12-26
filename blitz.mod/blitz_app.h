
#ifndef BLITZ_APP_H
#define BLITZ_APP_H

#include "blitz_types.h"

#ifdef __cplusplus
extern "C"{
#endif

/*
struct BBAppController{
	int (*shouldTerminate)();
};
*/

extern BBString*	bbAppDir;
extern BBString*	bbAppFile;
extern BBString*	bbAppTitle;
extern BBString*	bbLaunchDir;
extern BBArray*	bbAppArgs;

extern char * bbArgv0;

void		bbEnd();
void		bbOnEnd( void(*f)() );
void		bbEndWithCode( int code );

BBString*	bbReadStdin();
void		bbWriteStdout( BBString *t );
void		bbWriteStderr( BBString *t );

void		bbDelay( int ms );
int		bbMilliSecs();
int		bbIsMainThread();
void bbUDelay( int microseconds );

void		bbStartup( int argc,char *argv[],void *dummy1,void *dummy2 );

#ifdef _WIN32
int bbWriteConsole( BBString *text,int toError );
HICON bbAppIcon(HINSTANCE hInstance);
#endif

#ifdef __cplusplus
}
#endif

#endif
