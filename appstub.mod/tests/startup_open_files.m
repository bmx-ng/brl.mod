#import <AppKit/AppKit.h>
#include <brl.mod/blitz.mod/blitz.h>
#include <stdio.h>

void bbRegisterAppOpenFileHook(int (*hook)(NSApplication *, BBString *));

static int receivedFile;

static int openedFile(NSApplication *app, BBString *path) {
	fputs("opened ", stdout);
	bbWriteStdout(path);
	puts("");
	fflush(stdout);
	receivedFile = 1;
	return 1;
}

int WaitForOpenFile(void) {
	bbRegisterAppOpenFileHook(openedFile);
	puts("ready");
	fflush(stdout);
	NSDate *deadline = [NSDate dateWithTimeIntervalSinceNow:15];
	while (!receivedFile && [deadline timeIntervalSinceNow] > 0) {
		NSEvent *event = [NSApp nextEventMatchingMask:NSEventMaskAny
			untilDate:[NSDate dateWithTimeIntervalSinceNow:0.05] inMode:NSDefaultRunLoopMode dequeue:YES];
		if (event) [NSApp sendEvent:event];
	}
	return receivedFile;
}
