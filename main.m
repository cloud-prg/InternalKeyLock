// SPDX-License-Identifier: MIT
#import "keyboard.h"
// LSUIElement apps return through the status item instead of the Dock.
@interface KeyWindow : NSWindow
@end
@implementation KeyWindow
- (void)miniaturize:(id)sender {
    [self orderOut:sender];
}
- (BOOL)performKeyEquivalent:(NSEvent *)event {
    if ((event.modifierFlags & (NSEventModifierFlagCommand | NSEventModifierFlagControl |
                               NSEventModifierFlagOption | NSEventModifierFlagShift)) == NSEventModifierFlagCommand
        && [event.charactersIgnoringModifiers isEqualToString:@"m"]) {
        [self miniaturize:nil];
        return YES;
    }
    return [super performKeyEquivalent:event];
}
@end

@interface Controller : NSObject <NSApplicationDelegate> {
    NSStatusItem *item;
    xpc_connection_t channel;
    int sequence;
    BOOL wanted;
    NSTimer *timer;
    NSWindow *window;
    NSSwitch *power;
    NSTextField *status, *detail;
    NSImageView *icon;
}
@end
@implementation Controller
- (void)sync {
    if (!channel) {
        channel=xpc_connection_create_mach_service(SERVICE,dispatch_get_main_queue(),XPC_CONNECTION_MACH_SERVICE_PRIVILEGED);
        xpc_connection_set_event_handler(channel,^(xpc_object_t e){});
        xpc_connection_activate(channel);
    }
    int generation=++sequence;
    xpc_object_t request=xpc_dictionary_create_empty();
    xpc_dictionary_set_int64(request,"action",wanted ? 1:(power.enabled ? 0:2));
    xpc_connection_send_message_with_reply(channel,request,dispatch_get_main_queue(),^(xpc_object_t reply){
        if (generation!=self->sequence) return;
        BOOL online=xpc_get_type(reply)==XPC_TYPE_DICTIONARY;
        if (!online) {
            xpc_connection_cancel(self->channel);
            self->channel=nil;
        }
        BOOL locked=online && xpc_dictionary_get_bool(reply,"locked");
        BOOL failed=!online || locked!=self->wanted;
        self->power.enabled=YES;
        self->power.state=locked ? NSControlStateValueOff : NSControlStateValueOn;
        self->status.stringValue=!online ? @"后台未连接" : locked ? @"内置键盘已关闭" : failed ? @"未能关闭键盘" : @"内置键盘已开启";
        self->detail.stringValue=!online ? @"正在重新连接" : failed ? [NSString stringWithFormat:@"正在重试 · %08x",(unsigned)xpc_dictionary_get_int64(reply,"error")] : @"外接键盘和触控板不受影响";
        self->icon.contentTintColor=failed ? NSColor.systemOrangeColor : locked ? NSColor.secondaryLabelColor : NSColor.systemGreenColor;
        self->item.button.title=!online ? @"未连接" : locked ? @"内键关" : failed ? @"未锁 ⚠" : @"内键开";
        if (!online) self->power.enabled=NO;
    });
}
- (void)click {
    wanted=!wanted;
    power.enabled=NO;
    [self sync];
}
- (void)show {
    [NSApp activateIgnoringOtherApps:YES];
    [window makeKeyAndOrderFront:nil];
}
- (void)menuClick {
    if (NSApp.currentEvent.type == NSEventTypeRightMouseUp) [NSApp terminate:nil];
    else [self show];
}
- (void)makeWindow {
    window = [[KeyWindow alloc] initWithContentRect:NSMakeRect(0,0,350,124)
        styleMask:NSWindowStyleMaskTitled|NSWindowStyleMaskClosable|NSWindowStyleMaskMiniaturizable
        backing:NSBackingStoreBuffered defer:NO];
    window.title = @"内键锁";
    window.releasedWhenClosed = NO;
    window.movableByWindowBackground = YES;
    [window center];
    icon = [NSImageView imageViewWithImage:[NSImage imageWithSystemSymbolName:@"keyboard" accessibilityDescription:nil]];
    icon.symbolConfiguration = [NSImageSymbolConfiguration configurationWithPointSize:30 weight:NSFontWeightMedium];
    icon.frame = NSMakeRect(19,37,52,50);
    status = [NSTextField labelWithString:@""];
    status.font = [NSFont systemFontOfSize:21 weight:NSFontWeightSemibold];
    status.frame = NSMakeRect(81,61,190,30);
    detail = [NSTextField labelWithString:@""];
    detail.font = [NSFont systemFontOfSize:13];
    detail.textColor = NSColor.secondaryLabelColor;
    detail.frame = NSMakeRect(81,34,198,22);
    power = [NSSwitch new];
    power.controlSize = NSControlSizeLarge;
    [power sizeToFit];
    [power setFrameOrigin:NSMakePoint(328-power.frame.size.width,round(62-power.frame.size.height/2))];
    power.accessibilityLabel = @"内置键盘";
    power.target = self; power.action = @selector(click);
    for (NSView *v in @[icon,status,detail,power]) [window.contentView addSubview:v];
}
- (void)wake:(NSNotification *)n { [self sync]; }
- (BOOL)applicationShouldHandleReopen:(NSApplication *)app hasVisibleWindows:(BOOL)visible {
    [self show];
    return NO;
}
- (void)applicationWillTerminate:(NSNotification *)n { if (channel) xpc_connection_cancel(channel); }
- (void)applicationDidFinishLaunching:(NSNotification *)n {
    item = [NSStatusBar.systemStatusBar statusItemWithLength:NSVariableStatusItemLength];
    item.button.target = self; item.button.action = @selector(menuClick);
    [self makeWindow];
    [item.button sendActionOn:NSEventMaskLeftMouseUp|NSEventMaskRightMouseUp];
    [NSWorkspace.sharedWorkspace.notificationCenter addObserver:self selector:@selector(wake:) name:NSWorkspaceDidWakeNotification object:nil];
    if ([NSProcessInfo.processInfo.arguments containsObject:@"--window-test"]) {
        [self show];
        NSButton *button=[window standardWindowButton:NSWindowMiniaturizeButton];
        assert(button.enabled && window.visible);
        [button performClick:nil];
        assert(!window.visible);
        [self show];
        assert(window.visible);
        NSEvent *key=[NSEvent keyEventWithType:NSEventTypeKeyDown location:NSZeroPoint
            modifierFlags:NSEventModifierFlagCommand timestamp:0 windowNumber:window.windowNumber
            context:nil characters:@"m" charactersIgnoringModifiers:@"m" isARepeat:NO keyCode:46];
        assert([window performKeyEquivalent:key] && !window.visible);
        [self show];
        assert(window.visible);
        NSLog(@"Minimize, Cmd-M and restore passed");
        [NSApp terminate:nil];
        return;
    }
    [self sync];
    item.button.toolTip=@"点击显示内键锁 · 右键退出并恢复键盘";
    timer=[NSTimer scheduledTimerWithTimeInterval:2 repeats:YES block:^(NSTimer *t){[self sync];}];
    [self show];
}
@end
int main(int argc,char **argv) {
    @autoreleasepool {
        if (argc>1 && !strcmp(argv[1],"--check")) {
            io_service_t s=findKeyboard();
            if (!s) return 1;
            uint64_t rid=0; IORegistryEntryGetRegistryEntryID(s,&rid);
            printf("Target: 0x%llx\n",rid); IOObjectRelease(s);
            NSMutableDictionary *p=[@{@"Built-In":@YES,@"Product":@"Apple Internal Keyboard / Trackpad",@"Transport":@"FIFO",@"PrimaryUsagePage":@1,@"PrimaryUsage":@6} mutableCopy];
            assert(target(p)); p[@"Built-In"]=@NO; assert(!target(p));
            p[@"Built-In"]=@YES;
            for (NSNumber *u in @[@2,@12,@95]) {p[@"PrimaryUsage"]=u;assert(!target(p));}
            return 0;
        }
        if (argc==2 && !strcmp(argv[1],"--probe")) {
            xpc_connection_t c=xpc_connection_create_mach_service(SERVICE,NULL,XPC_CONNECTION_MACH_SERVICE_PRIVILEGED);
            xpc_connection_set_event_handler(c,^(xpc_object_t e){});
            xpc_connection_activate(c);
            int failed=0;
            for(int i=0;i<3;i++){
                xpc_object_t m=xpc_dictionary_create_empty();
                xpc_dictionary_set_int64(m,"action",i==2 ? 2:1);
                xpc_object_t r=xpc_connection_send_message_with_reply_sync(c,m);
                if(xpc_get_type(r)!=XPC_TYPE_DICTIONARY) {fprintf(stderr,"%s\n",xpc_dictionary_get_string(r,XPC_ERROR_KEY_DESCRIPTION));return 2;}
                BOOL locked=xpc_dictionary_get_bool(r,"locked");
                unsigned err=(unsigned)xpc_dictionary_get_int64(r,"error");
                printf("locked=%d error=%08x\n",locked,err);
                fflush(stdout);
                if(err || locked!=(i!=2)) failed=1;
                if(!i && locked) sleep(3);
            }
            xpc_connection_cancel(c);
            return failed;
        }
        NSApplication *app=NSApplication.sharedApplication;
        __attribute__((objc_precise_lifetime)) Controller *controller=[Controller new]; app.delegate=controller;
        [app run]; (void)controller;
    }
    return 0;
}
