// Loaded into Godot by tests/quiet/run.sh only. The test window opens behind everything else, without a Dock icon,
// and never takes the keyboard or the mouse. It keeps on drawing although nobody can see it.
#import <AppKit/AppKit.h>
#import <objc/runtime.h>

static void swap(Class c, SEL s, id block) {
	Method m = class_getInstanceMethod(c, s);
	if (m) method_setImplementation(m, imp_implementationWithBlock(block));
}

__attribute__((constructor)) static void quiet(void) {
	Class app = NSApplication.class, window = NSWindow.class;
	typedef BOOL (*Policy)(id, SEL, NSApplicationActivationPolicy);
	Policy policy = (Policy)method_getImplementation(class_getInstanceMethod(app, @selector(setActivationPolicy:)));
	swap(app, @selector(setActivationPolicy:), ^BOOL(id me, NSInteger p) { return policy(me, @selector(setActivationPolicy:), NSApplicationActivationPolicyAccessory); });
	swap(app, @selector(activateIgnoringOtherApps:), ^(id me, BOOL b) {});
	swap(app, @selector(activate), ^(id me) {});
	swap(NSRunningApplication.class, @selector(activateWithOptions:), ^BOOL(id me, NSUInteger o) { return NO; });
	swap(window, @selector(makeKeyAndOrderFront:), ^(NSWindow *me, id from) { [me orderBack:nil]; });
	swap(window, @selector(orderFront:), ^(NSWindow *me, id from) { [me orderBack:nil]; });
	swap(window, @selector(orderFrontRegardless), ^(NSWindow *me) { [me orderBack:nil]; });
	swap(window, @selector(makeKeyWindow), ^(NSWindow *me) {});
	swap(window, @selector(occlusionState), ^NSUInteger(NSWindow *me) { return NSWindowOcclusionStateVisible; });
}
