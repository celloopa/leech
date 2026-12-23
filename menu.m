// The menu bar item. It sleeps until it is opened, then asks `leech top` what is busy, and asks again only while it stays open.
#import <AppKit/AppKit.h>
#import <QuartzCore/QuartzCore.h>
#import <ServiceManagement/ServiceManagement.h>

static NSColor *blood(void) {
    return [NSColor colorWithName:nil dynamicProvider:^NSColor *(NSAppearance *a) {
        BOOL dark = [[a bestMatchFromAppearancesWithNames:@[NSAppearanceNameAqua, NSAppearanceNameDarkAqua]] isEqual:NSAppearanceNameDarkAqua];
        return dark ? [NSColor colorWithSRGBRed:1 green:.36 blue:.45 alpha:1] : [NSColor colorWithSRGBRed:.706 green:.075 blue:.176 alpha:1];
    }];
}

// A drop that fills to a level. The window server moves the liquid, so the rise costs this program nothing.
@interface Drop : NSView
@property CALayer *glass;
@property CAShapeLayer *liquid;
@property double level;
@end

@implementation Drop
- (instancetype)initWithFrame:(NSRect)r {
    self = [super initWithFrame:r];
    self.wantsLayer = YES;
    double w = r.size.width, h = r.size.height, m = w / 2;
    CGMutablePathRef p = CGPathCreateMutable();
    CGPathMoveToPoint(p, 0, m, h);
    CGPathAddCurveToPoint(p, 0, m + w * .12, h * .8, w, h * .6, w, m);
    CGPathAddArc(p, 0, m, m, m, 0, -M_PI, true);
    CGPathAddCurveToPoint(p, 0, 0, h * .6, m - w * .12, h * .8, m, h);
    CAShapeLayer *mask = [CAShapeLayer layer];
    mask.path = p;
    CGPathRelease(p);
    self.glass = [CALayer layer];
    self.glass.frame = self.bounds;
    self.glass.mask = mask;
    // Two waves wide, so it can slide by one wave while it rises.
    CGMutablePathRef q = CGPathCreateMutable();
    CGPathMoveToPoint(q, 0, 0, -h);
    for (int x = 0; x <= 2 * w; x++) CGPathAddLineToPoint(q, 0, x, 1.2 * sin(x / w * 2 * M_PI));
    CGPathAddLineToPoint(q, 0, 2 * w, -h);
    CGPathCloseSubpath(q);
    self.liquid = [CAShapeLayer layer];
    self.liquid.path = q;
    CGPathRelease(q);
    self.liquid.position = CGPointMake(0, -2);
    [self.glass addSublayer:self.liquid];
    [self.layer addSublayer:self.glass];
    return self;
}
- (void)viewDidChangeEffectiveAppearance { [self paint]; }
- (void)viewDidMoveToWindow { [self paint]; }
- (void)paint {
    [self.effectiveAppearance performAsCurrentDrawingAppearance:^{
        self.glass.backgroundColor = [NSColor.labelColor colorWithAlphaComponent:.14].CGColor;
        self.liquid.fillColor = blood().CGColor;
    }];
}
- (void)fillTo:(double)level {
    CGPoint from = self.liquid.position, to = CGPointMake(0, level <= 0 ? -2 : level * self.bounds.size.height);
    [CATransaction begin];
    CATransaction.disableActions = YES;
    self.liquid.position = to;
    [CATransaction commit];
    if (level <= 0 || fabs(from.y - to.y) < .5 || NSWorkspace.sharedWorkspace.accessibilityDisplayShouldReduceMotion) return;
    CABasicAnimation *a = [CABasicAnimation animationWithKeyPath:@"position"];
    a.fromValue = [NSValue valueWithPoint:NSMakePoint(-self.bounds.size.width, from.y)];
    a.toValue = [NSValue valueWithPoint:to];
    a.duration = .8;
    a.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseOut];
    [self.liquid addAnimation:a forKey:@"rise"];
}
@end

static const double WIDE = 330, NAME = 172, BAR = 50;

@interface LeechMenu : NSObject <NSMenuDelegate>
@property NSStatusItem *item;
@property NSMenu *menu;
@property BOOL open;
@property NSArray<Drop *> *drops;
@property NSArray<NSTextField *> *numbers;
@property NSArray<NSMenuItem *> *processor, *memory;
@property NSMenuItem *login;
@end

@implementation LeechMenu
- (NSTextField *)text:(NSString *)t size:(double)size weight:(NSFontWeight)w color:(NSColor *)c at:(NSRect)r in:(NSView *)v {
    NSTextField *f = [NSTextField labelWithString:t];
    f.font = [NSFont monospacedDigitSystemFontOfSize:size weight:w];
    f.textColor = c;
    f.frame = r;
    [v addSubview:f];
    return f;
}
- (void)top {
    NSView *v = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, WIDE, 58)];
    NSMutableArray *drops = [NSMutableArray new], *numbers = [NSMutableArray new];
    for (int i = 0; i < 2; i++) {
        double x = 18 + i * 156;
        Drop *d = [[Drop alloc] initWithFrame:NSMakeRect(x, 11, 27, 38)];
        [v addSubview:d];
        [drops addObject:d];
        [numbers addObject:[self text:@"–" size:22 weight:NSFontWeightSemibold color:NSColor.labelColor at:NSMakeRect(x + 36, 23, 100, 28) in:v]];
        [self text:i ? @"Memory in use" : @"Processor busy" size:11 weight:NSFontWeightRegular color:NSColor.secondaryLabelColor at:NSMakeRect(x + 36, 9, 110, 15) in:v];
    }
    self.drops = drops;
    self.numbers = numbers;
    [self.menu addItem:[NSMenuItem new]];
    self.menu.itemArray.lastObject.view = v;
}
- (void)heading:(NSString *)t {
    NSView *v = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, WIDE, 24)];
    [self text:t size:11 weight:NSFontWeightSemibold color:NSColor.secondaryLabelColor at:NSMakeRect(16, 3, WIDE - 32, 15) in:v];
    [self.menu addItem:[NSMenuItem new]];
    self.menu.itemArray.lastObject.view = v;
}
- (NSArray *)rows:(int)n {
    NSMutableArray *a = [NSMutableArray new];
    for (int i = 0; i < n; i++) {
        NSMenuItem *m = [self.menu addItemWithTitle:@"" action:@selector(show:) keyEquivalent:@""];
        m.target = self;
        [a addObject:m];
    }
    return a;
}
- (NSImage *)symbol:(NSString *)name {
    NSImage *i = [NSImage imageWithSystemSymbolName:name accessibilityDescription:nil];
    i = [self center:[i imageWithSymbolConfiguration:[NSImageSymbolConfiguration configurationWithPointSize:13 weight:NSFontWeightRegular]]];
    i.template = YES;
    return i;
}
// Every icon takes the same room, so the names line up.
- (NSImage *)center:(NSImage *)i {
    NSSize z = i.size;
    return [NSImage imageWithSize:NSMakeSize(20, 18) flipped:NO drawingHandler:^BOOL(NSRect r) {
        [i drawInRect:NSMakeRect((20 - z.width) / 2, (18 - z.height) / 2, z.width, z.height)];
        return YES;
    }];
}
// The app's own icon, or a sign for what the macOS worker does.
- (NSImage *)icon:(NSString *)name path:(NSString *)path {
    if (path.length) { NSImage *i = [NSWorkspace.sharedWorkspace iconForFile:path].copy; i.size = NSMakeSize(18, 18); return [self center:i]; }
    NSDictionary *signs = @{ @"Drawing": @"display", @"Spotlight": @"magnifyingglass", @"Playing": @"play.rectangle", @"Time Machine": @"clock.arrow.circlepath", @"Sound": @"speaker.wave.2",
        @"Accessibility": @"accessibility", @"On-device AI": @"sparkles", @"Taking": @"camera.viewfinder", @"macOS": @"apple.logo", @"Everything": @"ellipsis.circle" };
    for (NSString *k in signs) if ([name hasPrefix:k]) return [self symbol:signs[k]];
    return [self symbol:@"gearshape"];
}
- (void)set:(NSMenuItem *)i name:(NSString *)name value:(NSString *)value share:(double)share {
    NSFont *font = [NSFont monospacedDigitSystemFontOfSize:13 weight:NSFontWeightRegular];
    NSString *cut = name;
    for (NSUInteger n = name.length; n > 1 && [cut sizeWithAttributes:@{ NSFontAttributeName: font }].width > NAME; ) cut = [[name substringToIndex:--n] stringByAppendingString:@"…"];
    NSMutableParagraphStyle *p = [NSMutableParagraphStyle new];
    p.tabStops = @[[[NSTextTab alloc] initWithTextAlignment:NSTextAlignmentLeft location:NAME + 6 options:@{}], [[NSTextTab alloc] initWithTextAlignment:NSTextAlignmentRight location:WIDE - 48 options:@{}]];
    NSMutableAttributedString *s = [[NSMutableAttributedString alloc] initWithString:[cut stringByAppendingString:@"\t"]];
    if (share >= 0) {
        NSTextAttachment *bar = [NSTextAttachment new];
        bar.image = [NSImage imageWithSize:NSMakeSize(BAR, 4) flipped:NO drawingHandler:^BOOL(NSRect r) {
            [[NSColor.labelColor colorWithAlphaComponent:.14] setFill];
            [[NSBezierPath bezierPathWithRoundedRect:r xRadius:2 yRadius:2] fill];
            r.size.width = share > 0 ? MAX(4, r.size.width * MIN(1, share)) : 0;
            [blood() setFill];
            if (r.size.width) [[NSBezierPath bezierPathWithRoundedRect:r xRadius:2 yRadius:2] fill];
            return YES;
        }];
        bar.bounds = NSMakeRect(0, 2.5, BAR, 4);
        [s appendAttributedString:[NSAttributedString attributedStringWithAttachment:bar]];
    }
    [s appendAttributedString:[[NSAttributedString alloc] initWithString:[@"\t" stringByAppendingString:value]]];
    [s addAttributes:@{ NSParagraphStyleAttributeName: p, NSFontAttributeName: font } range:NSMakeRange(0, s.length)];
    i.attributedTitle = s;
    i.accessibilityLabel = [NSString stringWithFormat:@"%@, %@", name, value];
}
- (void)show:(NSMenuItem *)s { if ([s.representedObject length]) [NSWorkspace.sharedWorkspace openURL:[NSURL fileURLWithPath:s.representedObject]]; }
- (void)leech:(id)s {
    // .../Leech.app/Contents/Library/LoginItems/Leech Menu.app
    NSURL *u = NSBundle.mainBundle.bundleURL;
    for (int i = 0; i < 4; i++) u = u.URLByDeletingLastPathComponent;
    [NSWorkspace.sharedWorkspace openURL:u];
}
- (void)login:(id)s {
    SMAppService *me = SMAppService.mainAppService;
    if (me.status == SMAppServiceStatusEnabled) [me unregisterAndReturnError:nil]; else [me registerAndReturnError:nil];
}
- (void)build {
    [self top];
    [self.menu addItem:NSMenuItem.separatorItem];
    [self heading:@"Busiest right now"];
    self.processor = [self rows:6];
    [self.menu addItem:NSMenuItem.separatorItem];
    [self heading:@"Using the most memory"];
    self.memory = [self rows:5];
    [self.menu addItem:NSMenuItem.separatorItem];
    NSMenuItem *o = [self.menu addItemWithTitle:@"Open Leech" action:@selector(leech:) keyEquivalent:@""];
    o.target = self;
    o.image = [self symbol:@"macwindow"];
    self.login = [self.menu addItemWithTitle:@"" action:@selector(login:) keyEquivalent:@""];
    self.login.target = self;
    self.login.image = [self symbol:@"power"];
    [self.menu addItemWithTitle:@"Quit" action:@selector(terminate:) keyEquivalent:@""].image = [self symbol:@"xmark.circle"];
}
- (void)put:(NSArray *)apps in:(NSArray<NSMenuItem *> *)rows key:(NSString *)key {
    // A processor bar is full at a tenth of the Mac, or at the busiest app when that is more.
    double most = [key isEqual:@"tenths"] ? 100 : 1;
    for (NSDictionary *a in apps) if (![a[@"name"] isEqual:@"Everything else"]) most = MAX(most, [a[key] doubleValue]);
    for (NSUInteger i = 0; i < rows.count; i++) {
        NSDictionary *a = i < apps.count ? apps[i] : nil;
        double n = [a[key] doubleValue];
        NSString *v = !a ? @"" : [key isEqual:@"tenths"] ? (n < 10 ? @"<1%" : [NSString stringWithFormat:@"%.0f%%", n / 10])
            : n >= 1e9 ? [NSString stringWithFormat:@"%.1f GB", n / 1e9] : [NSString stringWithFormat:@"%.0f MB", n / 1e6];
        rows[i].representedObject = a[@"path"];
        rows[i].image = a ? [self icon:a[@"name"] path:a[@"path"]] : [self symbol:@"circle.dotted"];
        NSString *name = a ? [a[@"name"] stringByReplacingOccurrencesOfString:@" (macOS)" withString:@""] : i ? @"" : @"Checking";
        [self set:rows[i] name:name value:v share:[name isEqual:@"Everything else"] ? -1 : n / most];
    }
}
// The rows stay put and only their contents change, so the menu keeps its size and what is highlighted.
- (void)fill:(NSDictionary *)d {
    NSArray *rest = d ? @[@{ @"name": @"Everything else", @"path": @"", @"tenths": d[@"rest_tenths"] }] : @[];
    [self put:[d[@"processor"] ?: @[] arrayByAddingObjectsFromArray:rest] in:self.processor key:@"tenths"];
    [self put:d[@"memory"] in:self.memory key:@"bytes"];
    int now[2] = { [d[@"processor_percent"] intValue], 100 - [d[@"memory_free_percent"] intValue] };
    for (int i = 0; i < 2; i++) {
        self.numbers[i].stringValue = d ? [NSString stringWithFormat:@"%d%%", now[i]] : @"–";
        [self.drops[i] fillTo:d ? now[i] / 100.0 : 0];
    }
    [self set:self.login name:@"Start at login" value:SMAppService.mainAppService.status == SMAppServiceStatusEnabled ? @"On" : @"Off" share:-1];
}
- (void)look {
    NSTask *t = [NSTask new];
    NSPipe *p = [NSPipe pipe];
    t.executableURL = NSBundle.mainBundle.executableURL;
    t.arguments = @[@"top", @"--json"];
    t.standardOutput = p;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
        NSData *out = [t launchAndReturnError:nil] ? [p.fileHandleForReading readDataToEndOfFile] : nil;
        NSDictionary *d = out.length ? [NSJSONSerialization JSONObjectWithData:out options:0 error:nil] : nil;
        CFRunLoopPerformBlock(CFRunLoopGetMain(), kCFRunLoopCommonModes, ^{
            if (!self.open) return;
            if (d) [self fill:d];
            [NSRunLoop.mainRunLoop addTimer:[NSTimer timerWithTimeInterval:3 repeats:NO block:^(NSTimer *x) { if (self.open) [self look]; }] forMode:NSRunLoopCommonModes];
        });
        CFRunLoopWakeUp(CFRunLoopGetMain());
    });
}
- (void)menuWillOpen:(NSMenu *)m { self.open = YES; [self fill:nil]; [self look]; }
- (void)menuDidClose:(NSMenu *)m { self.open = NO; }
@end

void leech_menu_run(void) {
    @autoreleasepool {
        NSApplication *app = NSApplication.sharedApplication;
        app.activationPolicy = NSApplicationActivationPolicyAccessory;
        static LeechMenu *me;
        me = [LeechMenu new];
        me.menu = [NSMenu new];
        me.menu.delegate = me;
        me.menu.autoenablesItems = NO;
        me.item = [NSStatusBar.systemStatusBar statusItemWithLength:NSSquareStatusItemLength];
        me.item.button.image = [NSImage imageWithSystemSymbolName:@"drop.fill" accessibilityDescription:@"Leech"];
        me.item.menu = me.menu;
        [me build];
        [me fill:nil];
        [app run];
    }
}
