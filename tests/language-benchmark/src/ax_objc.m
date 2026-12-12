#import <AppKit/AppKit.h>
#include <ApplicationServices/ApplicationServices.h>
int main(void){ @autoreleasepool { [NSApplication sharedApplication]; printf("%d\n", AXIsProcessTrusted()); } return 0; }
