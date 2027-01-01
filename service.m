// SPDX-License-Identifier: MIT
#import "keyboard.h"
#import <sys/stat.h>
static IOHIDDeviceRef held;
static xpc_connection_t owner;
static BOOL activeUser(void) {
    struct stat st;
    return !stat("/dev/console",&st) && st.st_uid == CLIENT_UID;
}
static void releaseDevice(void) {
    if (held) {
        IOHIDDeviceClose(held,kIOHIDOptionsTypeSeizeDevice);
        CFRelease(held);
        held=NULL;
    }
    owner=nil;
}
static IOReturn acquire(xpc_connection_t client) {
    io_service_t s=findKeyboard();
    if (held && (!s || !IOObjectIsEqualTo(s,IOHIDDeviceGetService(held)))) releaseDevice();
    if (!s) return kIOReturnNoDevice;
    IOReturn result=0;
    if (!held) {
        IOHIDDeviceRef d=IOHIDDeviceCreate(NULL,s);
        result=kIOReturnNotOpen;
        if (d) { result=kIOReturnUnsupported;
            NSArray *pairs=CFBridgingRelease(IORegistryEntryCreateCFProperty(s,CFSTR("DeviceUsagePairs"),NULL,0));
            BOOL keyboard=NO, pointer=NO;
            for (NSDictionary *pair in pairs) {
                int page=[pair[@"DeviceUsagePage"] intValue], usage=[pair[@"DeviceUsage"] intValue];
                if (page==1 && usage==6) keyboard=YES;
                if (page==13 || (page==1 && (usage==1 || usage==2))) pointer=YES;
            }
            if (keyboard && !pointer)
                result=IOHIDDeviceOpen(d,kIOHIDOptionsTypeSeizeDevice);
            if (!result) {held=d; owner=client;} else CFRelease(d);
        }
    }
    IOObjectRelease(s);
    return result;
}
static void acceptClient(xpc_connection_t peer) {
    xpc_connection_set_target_queue(peer,dispatch_get_main_queue());
    xpc_connection_set_event_handler(peer, ^(xpc_object_t msg) {
        @autoreleasepool {
            if (xpc_get_type(msg)==XPC_TYPE_ERROR) {
                if (peer==owner) releaseDevice();
                return;
            }
            if (xpc_get_type(msg)!=XPC_TYPE_DICTIONARY || xpc_connection_get_euid(peer)!=CLIENT_UID) return;
            xpc_object_t reply=xpc_dictionary_create_reply(msg);
            if (!reply) return;
            int64_t action=xpc_dictionary_get_int64(msg,"action");
            IOReturn err=0;
            if (!activeUser()) {releaseDevice();err=kIOReturnNotPermitted;}
            else if (action==1) err=acquire(peer);
            else if (action==2) releaseDevice();
            xpc_dictionary_set_bool(reply,"locked",held!=NULL);
            xpc_dictionary_set_int64(reply,"error",err);
            xpc_connection_send_message(peer,reply);
        }
    });
    xpc_connection_activate(peer);
}
int main(int argc,char **argv) {
    @autoreleasepool {
        BOOL check=argc==2 && !strcmp(argv[1],"--check");
        xpc_connection_t listener=check ? xpc_connection_create(NULL,NULL) : xpc_connection_create_mach_service(SERVICE,dispatch_get_main_queue(),XPC_CONNECTION_MACH_SERVICE_LISTENER);
        if (!listener || xpc_connection_set_peer_code_signing_requirement(listener,"cdhash H\"" CLIENT_HASH "\"")) return 2;
        if (check) {
            xpc_connection_set_event_handler(listener,^(xpc_object_t e){}); xpc_connection_activate(listener); xpc_connection_cancel(listener);
            return activeUser() ? 0:3;
        }
        if (geteuid()!=0) _exit(4);
        xpc_connection_set_event_handler(listener,^(xpc_object_t peer){
            if (xpc_get_type(peer)==XPC_TYPE_CONNECTION) acceptClient(peer);
        });
        xpc_connection_activate(listener);
        dispatch_source_t watch=dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER,0,0,dispatch_get_main_queue());
        dispatch_source_set_timer(watch,dispatch_time(DISPATCH_TIME_NOW,NSEC_PER_SEC),NSEC_PER_SEC,100*NSEC_PER_MSEC);
        dispatch_source_set_event_handler(watch,^{ if (held && !activeUser()) releaseDevice(); });
        dispatch_resume(watch);
        dispatch_main();
    }
}
