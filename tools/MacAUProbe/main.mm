// Exercise the Cocoa entry point of the installed AUv2, as an in-process host.
#import <AppKit/AppKit.h>
#import <AudioToolbox/AudioToolbox.h>
#import <AudioUnit/AUCocoaUIView.h>
#include <cstdio>
#include <cstdlib>

static void check(bool condition, const char* reason)
{
    if (!condition)
    {
        std::fprintf(stderr, "%s\n", reason);
        std::exit(1);
    }
}

static id<AUCocoaUIBase> getViewFactory(AudioUnit unit)
{
    UInt32 bytes = sizeof(AudioUnitCocoaViewInfo);
    AudioUnitCocoaViewInfo info{};
    check(AudioUnitGetProperty(unit, kAudioUnitProperty_CocoaUI, kAudioUnitScope_Global, 0,
                               &info, &bytes) == noErr, "AU exposes no Cocoa editor factory");
    check(info.mCocoaAUViewBundleLocation != nullptr && info.mCocoaAUViewClass[0] != nullptr,
          "AU supplied incomplete Cocoa factory metadata");
    NSBundle* bundle = [NSBundle bundleWithURL:CFBridgingRelease(info.mCocoaAUViewBundleLocation)];
    NSString* className = CFBridgingRelease(info.mCocoaAUViewClass[0]);
    Class factoryClass = [bundle classNamed:className];
    check(factoryClass != Nil, "Cocoa factory class could not be resolved from the advertised bundle");
    id<AUCocoaUIBase> factory = [[factoryClass alloc] init];
    check([(NSObject*) factory respondsToSelector:@selector(uiViewForAudioUnit:withSize:)],
          "Cocoa factory does not implement the editor entry point");
    return factory;
}

static void verifyHostedView(NSView* view, NSWindow* window)
{
    check(view != nil && !view.hidden, "AU returned an empty or hidden editor");
    const auto size = view.frame.size;
    check(size.width >= 830 && size.height >= 430, "Cocoa editor has unexpected initial dimensions");
    check(view.subviews.count != 0, "Cocoa editor has no embedded native child");

    window.contentView = view;
    [window setContentSize:size];
    [view layoutSubtreeIfNeeded];
    [view displayIfNeeded];
    check(view.window == window && view.subviews.firstObject.window == window,
          "Cocoa editor was not attached to the host window");
}

int main()
{
    @autoreleasepool
    {
        [NSApplication sharedApplication];
        AudioComponentDescription description{0x61756678, 0x4c613736, 0x4c41736e, 0, 0};
        const auto component = AudioComponentFindNext(nullptr, &description);
        check(component != nullptr, "LAssassin-76 AU is not registered");
        AudioUnit unit = nullptr;
        check(AudioComponentInstanceNew(component, &unit) == noErr && unit != nullptr,
              "AU instance creation failed");

        id<AUCocoaUIBase> factory = getViewFactory(unit);
        NSWindow* window = [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, 1043, 543)
            styleMask:NSWindowStyleMaskTitled backing:NSBackingStoreBuffered defer:NO];
        @autoreleasepool
        {
            NSView* secondView = nil;
            @autoreleasepool
            {
                NSView* firstView = [factory uiViewForAudioUnit:unit withSize:NSMakeSize(1043, 543)];
                verifyHostedView(firstView, window);
                secondView = [factory uiViewForAudioUnit:unit withSize:NSMakeSize(1043, 543)];
                check(secondView != firstView, "AU must supply a distinct host view on the second request");
                verifyHostedView(secondView, window);
            }
            // Hosts can keep the previous wrapper alive during the next request.
            // Releasing that wrapper must leave the newly hosted editor intact.
            [secondView displayIfNeeded];
            check(secondView.window == window && secondView.subviews.count != 0,
                  "Releasing the first view detached the replacement editor");
            window.contentView = [[NSView alloc] initWithFrame:NSZeroRect];
        }
        @autoreleasepool
        {
            NSView* reopened = [factory uiViewForAudioUnit:unit withSize:NSMakeSize(1043, 543)];
            verifyHostedView(reopened, window);
            window.contentView = [[NSView alloc] initWithFrame:NSZeroRect];
        }
        check(AudioComponentInstanceDispose(unit) == noErr, "AU teardown failed");
        std::puts("PASS: AU Cocoa factory, native editor attachment, overlapping views and reopen");
    }
}
