// SPDX-License-Identifier: MIT
#import <Cocoa/Cocoa.h>
#import <IOKit/hid/IOHIDLib.h>

static BOOL target(NSDictionary *p) {
    return [p[@"Built-In"] boolValue] && [p[@"PrimaryUsagePage"] isEqual:@1]
        && [p[@"PrimaryUsage"] isEqual:@6]
        && [p[@"Product"] isEqual:@"Apple Internal Keyboard / Trackpad"]
        && [p[@"Transport"] isEqual:@"FIFO"];
}
static io_service_t findKeyboard(void) {
    io_iterator_t it = 0;
    if (IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("IOHIDDevice"), &it)) return 0;
    io_service_t s, found = 0;
    while ((s = IOIteratorNext(it))) {
        CFMutableDictionaryRef raw = NULL;
        if (!IORegistryEntryCreateCFProperties(s,&raw,NULL,0) && target(CFBridgingRelease(raw))) {
            if (!found) { found = s; continue; }
            IOObjectRelease(found); IOObjectRelease(s); found = 0; break;
        }
        IOObjectRelease(s);
    }
    IOObjectRelease(it);
    return found;
}
#import <xpc/xpc.h>
#define SERVICE "local.internalkeylock.service"
