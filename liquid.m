// Runs the shaders in liquid.blood on the graphics chip. The tank is its own small layer behind the window's text, so a
// frame touches nothing else and the rest of the app sleeps through it. It ticks only while Leech is working or the
// level is moving, and never when the window is hidden, in Low Power Mode or with Reduce Motion on.
#import <AppKit/AppKit.h>
#import <Metal/Metal.h>
#import <QuartzCore/QuartzCore.h>
#include <malloc/malloc.h>

enum { FPS = 60 };
extern void *blood_mac_nswindow(uint64_t host);

static id<MTLDevice> dev;
static id<MTLCommandQueue> queue;
static id<MTLRenderPipelineState> tank, bubbles, drops;
static id<MTLTexture> mark;
static CAMetalLayer *layer;
static NSView *view;
static dispatch_queue_t line;       // every variable below is touched only here
static CADisplayLink *beat;          // the screen's own clock, so frames land evenly
static bool ticking, hidden, placed, dark;
static CFTimeInterval last;
static float across, tall, scale = 1, goal_top, goal_low, busy;
static float top_, low_, stir, t_;

uint64_t leech_dark(void) { return [[NSUserDefaults.standardUserDefaults stringForKey:@"AppleInterfaceStyle"] isEqual:@"Dark"]; }

static bool still(void) { return NSProcessInfo.processInfo.lowPowerModeEnabled || NSWorkspace.sharedWorkspace.accessibilityDisplayShouldReduceMotion; }

static id<MTLRenderPipelineState> pipe_for(id<MTLLibrary> lib, NSString *from, NSString *name, MTLPixelFormat format, bool over) {
    MTLRenderPipelineDescriptor *d = [MTLRenderPipelineDescriptor new];
    d.vertexFunction = [lib newFunctionWithName:from];
    d.fragmentFunction = [lib newFunctionWithName:name];
    d.colorAttachments[0].pixelFormat = format;
    d.colorAttachments[0].blendingEnabled = over;
    d.colorAttachments[0].destinationRGBBlendFactor = MTLBlendFactorOneMinusSourceAlpha;
    d.colorAttachments[0].destinationAlphaBlendFactor = MTLBlendFactorOneMinusSourceAlpha;
    return [dev newRenderPipelineStateWithDescriptor:d error:nil];
}

static void encode(id<MTLCommandBuffer> cb, id<MTLTexture> to, id<MTLRenderPipelineState> pipe, const float *nums) {
    MTLRenderPassDescriptor *p = [MTLRenderPassDescriptor renderPassDescriptor];
    p.colorAttachments[0].texture = to;
    p.colorAttachments[0].loadAction = MTLLoadActionDontCare;
    p.colorAttachments[0].storeAction = MTLStoreActionStore;
    id<MTLRenderCommandEncoder> e = [cb renderCommandEncoderWithDescriptor:p];
    [e setRenderPipelineState:pipe];
    [e setFragmentBytes:nums length:8 * sizeof(float) atIndex:0];
    [e drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:3];
    if (pipe == tank) {
        [e setRenderPipelineState:bubbles];
        [e setVertexBytes:nums length:8 * sizeof(float) atIndex:0];
        [e drawPrimitives:MTLPrimitiveTypeTriangleStrip vertexStart:0 vertexCount:4 instanceCount:18];
    }
    [e endEncoding];
}

static void draw(void) {
    if (across < 1 || tall < 1) return;
    @autoreleasepool {
        id<CAMetalDrawable> d = [layer nextDrawable];
        if (!d) return;
        float nums[8] = { across, tall, top_, low_, stir, t_, scale, dark };
        id<MTLCommandBuffer> cb = [queue commandBufferWithUnretainedReferences];
        encode(cb, d.texture, tank, nums);
        [cb presentDrawable:d];
        [cb commit];
    }
}

static void tick(void) {
    CFTimeInterval now = CACurrentMediaTime();
    float dt = MIN((float)(now - last), 0.1f);
    last = now;
    float gap = fabsf(goal_top - top_) + fabsf(goal_low - low_), ease = 1 - expf(-dt * 3.2f);
    top_ += (goal_top - top_) * ease;
    low_ += (goal_low - low_) * ease;
    float want = MIN(busy + gap * 14, 1);
    stir += (want - stir) * (1 - expf(-dt * (want > stir ? 5.0f : 1.3f)));
    t_ += dt * (0.35f + stir * 0.9f);
    bool rest = busy == 0 && stir < 0.012f && gap < 0.0004f;
    if (rest) { top_ = goal_top; low_ = goal_low; stir = 0; }
    if (rest || hidden) { beat.paused = YES; ticking = false; }
    draw();
}

// Starts ticking when there is something to show; otherwise settles in one frame.
static void wake(void) {
    bool move = busy > 0 || goal_top != top_ || goal_low != low_ || stir > 0;
    if (!placed || still()) {
        placed = true;
        if (ticking) { beat.paused = YES; ticking = false; }
        top_ = goal_top; low_ = goal_low; stir = 0;
        draw();
        if (still()) return;
        move = busy > 0;
    }
    if (move && !hidden && !ticking) { ticking = true; last = CACurrentMediaTime(); beat.paused = NO; }
}

static void fit(void) {
    CGSize z = view.bounds.size;
    float k = view.window.backingScaleFactor;
    dispatch_async(line, ^{
        across = z.width; tall = z.height; scale = k;
        layer.contentsScale = k;
        layer.drawableSize = CGSizeMake(z.width * k, z.height * k);
        if (placed) draw();
    });
}

@interface Beat : NSObject
@end
@implementation Beat
- (void)on:(CADisplayLink *)l { dispatch_sync(line, ^{ if (ticking) tick(); }); }
// Its own thread, so a busy window never makes the liquid stutter.
- (void)run {
    [beat addToRunLoop:NSRunLoop.currentRunLoop forMode:NSDefaultRunLoopMode];
    for (;;) [NSRunLoop.currentRunLoop runMode:NSDefaultRunLoopMode beforeDate:NSDate.distantFuture];
}
@end

// Puts the liquid behind the first `width` points of the window. Returns 1 when it is there.
uint64_t leech_liquid_open(uint64_t host, float width, const uint8_t *src, size_t len) {
    @autoreleasepool {
        if (layer) return 1;
        NSWindow *win = (__bridge NSWindow *)blood_mac_nswindow(host);
        NSView *root = win.contentView, *front = nil;
        for (NSView *v in root.subviews) if ([v.layer isKindOfClass:CAMetalLayer.class]) { front = v; break; }
        dev = MTLCreateSystemDefaultDevice();
        if (!front || !dev) return 0;
        NSError *err = nil;
        id<MTLLibrary> lib = [dev newLibraryWithSource:[[NSString alloc] initWithBytes:src length:len encoding:NSUTF8StringEncoding] options:nil error:&err];
        if (!lib) { NSLog(@"leech: shader: %@", err); return 0; }
        // The tank writes colours as the eye reads them, so it needs no conversion. The mark's format is the window kit's.
        tank = pipe_for(lib, @"whole", @"tank", MTLPixelFormatBGRA8Unorm, false);
        bubbles = pipe_for(lib, @"bubble", @"shine", MTLPixelFormatBGRA8Unorm, true);
        drops = pipe_for(lib, @"whole", @"drops", MTLPixelFormatBGRA8Unorm_sRGB, false);
        queue = [dev newCommandQueue];
        if (!tank || !bubbles || !drops || !queue) return 0;
        layer = [CAMetalLayer layer];
        layer.device = dev;
        layer.pixelFormat = MTLPixelFormatBGRA8Unorm;
        layer.colorspace = ((CAMetalLayer *)front.layer).colorspace;
        // One picture on screen and one being drawn is enough at these rates, and each window-sized one is large.
        layer.maximumDrawableCount = 2;
        ((CAMetalLayer *)front.layer).maximumDrawableCount = 2;
        layer.opaque = YES;
        view = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, width, root.bounds.size.height)];
        view.layer = layer;
        view.wantsLayer = YES;
        view.autoresizingMask = NSViewHeightSizable;
        view.postsFrameChangedNotifications = YES;
        [root addSubview:view positioned:NSWindowBelow relativeTo:front];
        line = dispatch_queue_create("leech.liquid", dispatch_queue_attr_make_with_qos_class(NULL, QOS_CLASS_USER_INTERACTIVE, 0));
        Beat *b = [Beat new];
        beat = [view displayLinkWithTarget:b selector:@selector(on:)];
        beat.preferredFrameRateRange = CAFrameRateRangeMake(FPS, FPS, FPS);
        beat.paused = YES;
        NSThread *own = [[NSThread alloc] initWithTarget:b selector:@selector(run) object:nil];
        own.qualityOfService = NSQualityOfServiceUserInteractive;
        [own start];
        NSNotificationCenter *nc = NSNotificationCenter.defaultCenter;
        [nc addObserverForName:NSViewFrameDidChangeNotification object:view queue:nil usingBlock:^(NSNotification *n) { fit(); }];
        [nc addObserverForName:NSWindowDidChangeBackingPropertiesNotification object:win queue:nil usingBlock:^(NSNotification *n) { fit(); }];
        [nc addObserverForName:NSWindowDidChangeOcclusionStateNotification object:win queue:nil usingBlock:^(NSNotification *n) {
            bool h = !(win.occlusionState & NSWindowOcclusionStateVisible);
            dispatch_async(line, ^{ hidden = h; if (!h) wake(); });
        }];
        dark = leech_dark();
        [NSDistributedNotificationCenter.defaultCenter addObserverForName:@"AppleInterfaceThemeChangedNotification" object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *n) {
            bool d = leech_dark();
            dispatch_async(line, ^{ dark = d; if (placed && !ticking) draw(); });
            // An empty event, so the window notices even while it is asleep.
            [NSApp postEvent:[NSEvent otherEventWithType:NSEventTypeApplicationDefined location:NSZeroPoint modifierFlags:0 timestamp:0 windowNumber:0 context:nil subtype:0 data1:0 data2:0] atStart:NO];
        }];
        fit();
        return 1;
    }
}

// Where the levels should go, as shares of the disk, and how hard Leech is working.
void leech_liquid_goal(float top, float low, float work) {
    if (!layer) return;
    dispatch_async(line, ^{ goal_top = top; goal_low = low; busy = work; wake(); });
}

// The loading mark, drawn once at `side` pixels square. Returns its texture, or 0.
uint64_t leech_liquid_mark(uint64_t side) {
    if (!queue) return 0;
    @autoreleasepool {
        MTLTextureDescriptor *d = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatBGRA8Unorm_sRGB width:side height:side mipmapped:NO];
        d.usage = MTLTextureUsageRenderTarget | MTLTextureUsageShaderRead;
        d.storageMode = MTLStorageModePrivate;
        mark = [dev newTextureWithDescriptor:d];
        float nums[8] = { side, side, 0, 0, 0, 0.9f, 1, 0 };
        id<MTLCommandBuffer> cb = [queue commandBuffer];
        encode(cb, mark, drops, nums);
        [cb commit];
        [cb waitUntilCompleted];
        return (uint64_t)(uintptr_t)(__bridge void *)mark;
    }
}

// Hands memory that reading a feed left behind back to macOS.
void leech_give_back(void) { malloc_zone_pressure_relief(NULL, 0); }
