/* macOS platform layer (macOS 10.13 and later, Intel and Apple silicon). System frameworks only.
   - Display: a resizable window showing the 640x480 8-bit frame through a Core Animation layer (nearest
     neighbour), letterboxed to keep 4:3. Ctrl+Cmd+F, Option+Return or F11 toggles full screen.
   - Input: mouse and keyboard, as the original. The game draws its own cursor, so the macOS cursor is hidden
     over the picture while it does.
   - Sound: an Audio Queue, mono 16-bit 22050 Hz, filled from the queue's own thread.
   - Data: --data <disc root>, else inside the app (make mac-package), else the app's folder or a folder above it, else the folder picked last time, else
     any local volume holding RSC and scripts (the game CD), else a folder picked in a dialog (kept in cf4.ini).
   - Saves: 4THADV.DAT (and cf4.ini, cf4.log) in ~/Library/Application Support/CF4. Not beside the app: macOS runs
     downloaded apps from a random read-only folder. */
#import <Cocoa/Cocoa.h>
#import <QuartzCore/QuartzCore.h>
#include <AudioToolbox/AudioToolbox.h>
#include <dirent.h>
#include <pthread.h>
#include <sys/stat.h>
#include <time.h>
#include "platform.h"

#define APP_TITLE @"ClueFinders 4th Grade Adventures"

@interface GameView : NSView
@end
@interface GameDelegate : NSObject <NSApplicationDelegate, NSWindowDelegate>
@end

static NSWindow *g_window;
static GameView *g_gview;
static GameDelegate *g_delegate;    /* NSApp and NSWindow hold their delegates weakly */
static CALayer *g_picture;          /* the 640x480 picture; its frame is where it is drawn in the view */
static NSCursor *g_blank;           /* a transparent cursor */
static CGColorSpaceRef g_cspace;
static id g_activity;
static int g_running;               /* the main loop has started: the players are loaded */
static int g_closing;
static int g_engine_cursor = 1, g_cursor_hidden;
static char g_app_dir[512], g_save_dir[480], g_save_file[512];
static FILE *g_logf;
static u64 g_t0;

/* ---------- events ---------- */

#define EVQ 256
static PlatEvent g_evq[EVQ];
static int g_evh, g_evt;

static void push_event(int type, int x, int y, int key, int mods) {
    int n = (g_evt + 1) % EVQ;
    if (n == g_evh) return;   /* full: drop */
    g_evq[g_evt].type = type; g_evq[g_evt].x = x; g_evq[g_evt].y = y;
    g_evq[g_evt].key = key; g_evq[g_evt].mods = mods;
    g_evt = n;
}

static int event_mods(NSEvent *e) {
    NSEventModifierFlags f = e.modifierFlags;
    return ((f & NSEventModifierFlagShift) ? 1 : 0) | ((f & NSEventModifierFlagControl) ? 2 : 0) |
           ((f & NSEventModifierFlagOption) ? 4 : 0);
}

static int clampi(int v, int hi) { return v < 0 ? 0 : v > hi ? hi : v; }

static void push_mouse(int type, NSEvent *e) {
    NSPoint p = [g_gview convertPoint:e.locationInWindow fromView:nil];
    CGRect r = g_picture.frame;
    if (r.size.width <= 0 || r.size.height <= 0) return;
    /* the view's y goes up, the game's down */
    push_event(type, clampi((int)floor((p.x - r.origin.x) * SCREEN_W / r.size.width), SCREEN_W - 1),
               clampi((int)floor((CGRectGetMaxY(r) - p.y) * SCREEN_H / r.size.height), SCREEN_H - 1), 0,
               type == EV_MOUSEMOVE ? 0 : event_mods(e));
}

static int is_fullscreen(void) { return (g_window.styleMask & NSWindowStyleMaskFullScreen) != 0; }

/* ---------- display ---------- */

static void layout_picture(void) {
    CGFloat s = g_window ? g_window.backingScaleFactor : 1;
    /* work in the display's own pixels, so the picture stays sharp on Retina screens */
    int cw = (int)(g_gview.bounds.size.width * s), ch = (int)(g_gview.bounds.size.height * s), w, h;
    if (cw * SCREEN_H >= ch * SCREEN_W) { h = ch; w = ch * SCREEN_W / SCREEN_H; }
    else { w = cw; h = cw * SCREEN_H / SCREEN_W; }
    /* snap to a whole multiple when it is close, so pixels stay even */
    if (w >= SCREEN_W && (w % SCREEN_W) < 16) { w -= w % SCREEN_W; h = w * SCREEN_H / SCREEN_W; }
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    g_picture.frame = CGRectMake(((cw - w) / 2) / s, ((ch - h) / 2) / s, w / s, h / s);
    [CATransaction commit];
    [g_window invalidateCursorRectsForView:g_gview];
}

@implementation GameView
- (void)resetCursorRects { if (g_engine_cursor) [self addCursorRect:NSRectFromCGRect(g_picture.frame) cursor:g_blank]; }
- (BOOL)acceptsFirstResponder { return YES; }
- (BOOL)isOpaque { return YES; }
- (BOOL)acceptsFirstMouse:(NSEvent *)e { (void)e; return YES; }   /* the click that activates the window counts, as on Windows */
- (void)setFrameSize:(NSSize)size { [super setFrameSize:size]; layout_picture(); }
- (void)viewDidChangeBackingProperties { [super viewDidChangeBackingProperties]; layout_picture(); }

- (void)mouseDown:(NSEvent *)e { push_mouse(EV_MOUSEDOWN, e); }
- (void)mouseUp:(NSEvent *)e { push_mouse(EV_MOUSEUP, e); }
- (void)mouseDragged:(NSEvent *)e { push_mouse(EV_MOUSEMOVE, e); }
- (void)mouseMoved:(NSEvent *)e {
    /* also sent for moves over the title bar and outside the window */
    if (NSPointInRect([self convertPoint:e.locationInWindow fromView:nil], self.bounds)) push_mouse(EV_MOUSEMOVE, e);
}

- (void)keyDown:(NSEvent *)e {
    int k = 0, mods = event_mods(e);
    if (e.modifierFlags & NSEventModifierFlagCommand) return;   /* menu shortcuts never reach the game */
    switch (e.keyCode) {   /* the same on every keyboard layout */
    case 36:
        if (mods & 4) { if (!e.isARepeat) [g_window toggleFullScreen:nil]; return; }   /* Option+Return */
        k = KEY_RETURN; break;
    case 103: if (!e.isARepeat) [g_window toggleFullScreen:nil]; return;               /* F11 */
    case 53:
        if (is_fullscreen() && (mods & 1)) { [g_window toggleFullScreen:nil]; return; }   /* Shift+Esc */
        k = KEY_ESCAPE; break;
    case 76: k = KEY_ENTER; break;
    case 48: k = KEY_TAB; break;
    case 49: k = KEY_SPACE; break;
    case 51: k = KEY_BACKSPACE; break;
    case 117: k = KEY_DELETE; break;
    case 123: k = KEY_LEFT; break;
    case 124: k = KEY_RIGHT; break;
    case 125: k = KEY_DOWN; break;
    case 126: k = KEY_UP; break;
    default: {
        /* with Ctrl, characters holds a control code */
        NSString *s = (mods & 2) ? e.charactersIgnoringModifiers.lowercaseString : e.characters;
        unichar c = s.length == 1 ? [s characterAtIndex:0] : 0;
        if (mods & 2) { if ((c >= 'a' && c <= 'z') || (c >= '0' && c <= '9')) k = c; }
        else if (c > 32 && c < 256 && c != 127) k = c;
    }
    }
    if (k) push_event(EV_KEYDOWN, 0, 0, k, mods);
}
@end

@implementation GameDelegate
- (BOOL)windowShouldClose:(NSWindow *)w { (void)w; g_closing = 1; return NO; }   /* main() saves and shuts down */
- (NSApplicationTerminateReply)applicationShouldTerminate:(NSApplication *)app {
    void save_write(void);
    (void)app;
    if (!g_running) return NSTerminateNow;   /* still asking for the game's folder: nothing to save yet */
    g_closing = 1;
    /* Logging out or shutting down: refusing would cancel that, so save here and go. */
    if ([[NSAppleEventManager sharedAppleEventManager].currentAppleEvent attributeDescriptorForKeyword:kAEQuitReason]) {
        save_write();
        return NSTerminateNow;
    }
    return NSTerminateCancel;   /* Cmd+Q: the main loop ends and main() saves */
}
@end

static void create_menu(void) {
    NSMenu *bar = [NSMenu new], *m = [NSMenu new];
    NSMenuItem *it = [bar addItemWithTitle:@"" action:nil keyEquivalent:@""];
    [m addItemWithTitle:@"About CF4" action:@selector(orderFrontStandardAboutPanel:) keyEquivalent:@""];
    [m addItem:[NSMenuItem separatorItem]];
    [m addItemWithTitle:@"Hide CF4" action:@selector(hide:) keyEquivalent:@"h"];
    [m addItemWithTitle:@"Hide Others" action:@selector(hideOtherApplications:) keyEquivalent:@"h"]
        .keyEquivalentModifierMask = NSEventModifierFlagCommand | NSEventModifierFlagOption;
    [m addItem:[NSMenuItem separatorItem]];
    [m addItemWithTitle:@"Quit CF4" action:@selector(terminate:) keyEquivalent:@"q"];
    it.submenu = m;

    it = [bar addItemWithTitle:@"" action:nil keyEquivalent:@""];
    m = [[NSMenu alloc] initWithTitle:@"Window"];
    [m addItemWithTitle:@"Close" action:@selector(performClose:) keyEquivalent:@"w"];
    [m addItemWithTitle:@"Minimize" action:@selector(performMiniaturize:) keyEquivalent:@"m"];
    [m addItemWithTitle:@"Enter Full Screen" action:@selector(toggleFullScreen:) keyEquivalent:@"f"]
        .keyEquivalentModifierMask = NSEventModifierFlagCommand | NSEventModifierFlagControl;
    it.submenu = m;
    NSApp.mainMenu = bar;
}

static void create_window(void) {
    NSWindowStyleMask style = NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable |
                              NSWindowStyleMaskResizable;
    NSRect work = [NSScreen mainScreen].visibleFrame;
    NSSize fit = [NSWindow contentRectForFrameRect:work styleMask:style].size;
    int scale = 1;
    /* the largest whole scale that fits the desktop */
    while (SCREEN_W * (scale + 1) <= fit.width && SCREEN_H * (scale + 1) <= fit.height) scale++;
    g_window = [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, SCREEN_W * scale, SCREEN_H * scale)
                                           styleMask:style backing:NSBackingStoreBuffered defer:NO];
    g_window.releasedWhenClosed = NO;
    g_window.title = APP_TITLE;
    g_window.delegate = g_delegate;
    g_window.contentMinSize = NSMakeSize(SCREEN_W / 2, SCREEN_H / 2);
    g_window.collectionBehavior = NSWindowCollectionBehaviorFullScreenPrimary;
    g_window.tabbingMode = NSWindowTabbingModeDisallowed;
    g_window.backgroundColor = [NSColor blackColor];
    g_window.acceptsMouseMovedEvents = YES;

    g_picture = [CALayer layer];
    g_picture.magnificationFilter = kCAFilterNearest;
    g_picture.opaque = YES;
    g_gview = [[GameView alloc] initWithFrame:NSMakeRect(0, 0, SCREEN_W * scale, SCREEN_H * scale)];
    g_gview.wantsLayer = YES;
    g_gview.layer.backgroundColor = CGColorGetConstantColor(kCGColorBlack);
    [g_gview.layer addSublayer:g_picture];
    g_window.contentView = g_gview;
    layout_picture();
    [g_window makeFirstResponder:g_gview];
    [g_window setFrameOrigin:NSMakePoint(NSMidX(work) - g_window.frame.size.width / 2,
                                         NSMidY(work) - g_window.frame.size.height / 2)];
    [g_window makeKeyAndOrderFront:nil];
}

void plat_present(const u8 *pixels, const u8 *palette) {
    @autoreleasepool {
        u32 pal[256], *px;
        int i;
        NSMutableData *d = [NSMutableData dataWithLength:SCREEN_W * SCREEN_H * 4];
        CGDataProviderRef prov;
        CGImageRef img;
        for (i = 0; i < 256; i++) pal[i] = (u32)palette[i * 3] << 16 | (u32)palette[i * 3 + 1] << 8 | palette[i * 3 + 2];
        px = d.mutableBytes;
        for (i = 0; i < SCREEN_W * SCREEN_H; i++) px[i] = pal[pixels[i]];
        prov = CGDataProviderCreateWithCFData((__bridge CFDataRef)d);
        img = CGImageCreate(SCREEN_W, SCREEN_H, 8, 32, SCREEN_W * 4, g_cspace,
                            (CGBitmapInfo)kCGImageAlphaNoneSkipFirst | kCGBitmapByteOrder32Host, prov, NULL, false,
                            kCGRenderingIntentDefault);
        [CATransaction begin];
        [CATransaction setDisableActions:YES];
        g_picture.contents = (__bridge id)img;
        [CATransaction commit];
        CGImageRelease(img);
        CGDataProviderRelease(prov);
    }
}

/* Keep the macOS cursor away while the game draws its own: only over the picture, and not under a menu or another
   window. Hiding alone isn't enough: macOS can show a hidden cursor again (or ignore the request while the app is
   still coming to the front) without telling the app. So the cursor is also made transparent, again every frame.
   NSCursor counts hides, so each one is undone exactly once. */
static void update_cursor(void) {
    int hide = 0;
    if (g_engine_cursor && NSApp.active && g_window.visible) {
        NSPoint p = [NSEvent mouseLocation];
        NSRect r = [g_window convertRectToScreen:[g_gview convertRect:g_picture.frame toView:nil]];
        hide = NSPointInRect(p, r) && [NSWindow windowNumberAtPoint:p belowWindowWithWindowNumber:0] == g_window.windowNumber;
    }
    if (hide) [g_blank set];
    if (hide == g_cursor_hidden) return;
    g_cursor_hidden = hide;
    if (hide) [NSCursor hide];
    else { [[NSCursor arrowCursor] set]; [NSCursor unhide]; }
}

void plat_cursor_drawn(int drawn) {
    if (drawn == g_engine_cursor) return;
    g_engine_cursor = drawn;   /* applied by the next pump */
    [g_window invalidateCursorRectsForView:g_gview];
}

/* handle waiting events; with a date, wait until then for the first one */
static void pump(NSDate *until) {
    @autoreleasepool {
        NSEvent *e;
        while ((e = [NSApp nextEventMatchingMask:NSEventMaskAny untilDate:until inMode:NSDefaultRunLoopMode dequeue:YES])) {
            [NSApp sendEvent:e];
            until = nil;
        }
        update_cursor();
    }
}

int plat_poll_event(PlatEvent *e) {
    g_running = 1;
    if (g_evh == g_evt) pump(nil);
    if (g_evh == g_evt) return 0;
    *e = g_evq[g_evh];
    g_evh = (g_evh + 1) % EVQ;
    return 1;
}

int plat_should_quit(void) { return g_closing; }

/* ---------- files ---------- */

/* find an entry of a folder whatever its upper / lower case (the volume may be case-sensitive) */
static int lookup_ci(const char *dir, const char *name, char *out, size_t outsz) {
    struct dirent *e;
    DIR *d = opendir(dir);
    int ok = 0;
    if (!d) return 0;
    while (!ok && (e = readdir(d)))
        if (str_ieq(e->d_name, name)) ok = snprintf(out, outsz, "%s/%s", dir, e->d_name) < (int)outsz;
    closedir(d);
    return ok;
}

int plat_find_file_ci(const char *subdir, const char *name, char *out, size_t outsz) {
    char dir[1024];
    return lookup_ci(g_data_root, subdir, dir, sizeof dir) && lookup_ci(dir, name, out, outsz);
}

static int by_name(const void *a, const void *b) { return strcasecmp(*(char *const *)a, *(char *const *)b); }

int plat_list_dir(const char *subdir, void (*fn)(const char *name, void *ctx), void *ctx) {
    char dir[1024], **names = NULL;
    struct dirent *e;
    DIR *d;
    int i, n = 0, cap = 0;
    if (!lookup_ci(g_data_root, subdir, dir, sizeof dir) || !(d = opendir(dir))) return 0;
    while ((e = readdir(d))) {
        if (e->d_name[0] == '.' || e->d_type == DT_DIR) continue;
        if (n == cap) { cap = cap * 2 + 64; names = xrealloc(names, (size_t)cap * sizeof *names); }
        names[n++] = xstrdup(e->d_name);
    }
    closedir(d);
    /* In name order, as Windows lists a CD or an NTFS folder: APFS has no order, and archives registered later are
       searched first. */
    if (n) qsort(names, (size_t)n, sizeof *names, by_name);
    for (i = 0; i < n; i++) { fn(names[i], ctx); free(names[i]); }
    free(names);
    return n;
}

const char *plat_save_path(void) { return g_save_file; }

/* a folder holding the game: RSC and scripts with STARTUP.MPS */
static int is_disc_root(const char *root) {
    char p[1024], q[1024];
    struct stat st;
    return strlen(root) < sizeof g_data_root && lookup_ci(root, "RSC", p, sizeof p) && stat(p, &st) == 0 &&
           S_ISDIR(st.st_mode) && lookup_ci(root, "scripts", p, sizeof p) && lookup_ci(p, "STARTUP.MPS", q, sizeof q);
}

static int use_root(const char *root) {
    if (!root || !is_disc_root(root)) return 0;
    if (root != g_data_root) snprintf(g_data_root, sizeof g_data_root, "%s", root);
    return 1;
}

static int find_data_root(void) {
    char p[1024];
    FILE *f;
    int i, pass, ok = 0;
    NSArray<NSURLResourceKey> *keys = @[NSURLVolumeIsLocalKey, NSURLVolumeIsReadOnlyKey];
    if (g_data_root[0] && use_root(g_data_root)) return 1;
    /* a packaged app carries the game in Contents/Resources */
    if (use_root([NSBundle mainBundle].resourcePath.fileSystemRepresentation)) return 1;
    /* the app's folder and up to three folders above it */
    snprintf(p, sizeof p, "%s", g_app_dir);
    for (i = 0; i < 4 && p[0]; i++) {
        char *s;
        if (use_root(p)) return 1;
        if (!(s = strrchr(p, '/'))) break;
        *s = 0;
    }
    /* the folder chosen last time */
    snprintf(p, sizeof p, "%s/cf4.ini", g_save_dir);
    if ((f = fopen(p, "r"))) {
        while (!ok && fgets(p, sizeof p, f)) {
            p[strcspn(p, "\r\n")] = 0;
            if (!strncmp(p, "DataFolder=", 11)) ok = use_root(p + 11);
        }
        fclose(f);
        if (ok) return 1;
    }
    /* the game CD, or a mounted image of it: read-only volumes first */
    for (pass = 0; pass < 2; pass++) {
        for (NSURL *u in [[NSFileManager defaultManager] mountedVolumeURLsIncludingResourceValuesForKeys:keys
                                                         options:NSVolumeEnumerationSkipHiddenVolumes]) {
            NSDictionary *v = [u resourceValuesForKeys:keys error:nil];
            if (![v[NSURLVolumeIsLocalKey] boolValue] || [u.path isEqualToString:@"/"]) continue;
            if ([v[NSURLVolumeIsReadOnlyKey] boolValue] != (pass == 0)) continue;
            if (use_root(u.fileSystemRepresentation)) return 1;
        }
    }
    return 0;
}

static NSModalResponse message(NSString *text, NSString *info, NSString *button, NSString *button2) {
    NSAlert *a = [NSAlert new];
    a.messageText = text;
    a.informativeText = info;
    [a addButtonWithTitle:button];
    if (button2) [a addButtonWithTitle:button2];
    return [a runModal];
}

/* ask for the folder: the CD, or a copy of the CD on disk */
static int pick_data_root(void) {
    for (;;) {
        NSOpenPanel *op = [NSOpenPanel openPanel];
        op.canChooseDirectories = YES;
        op.canChooseFiles = NO;
        op.title = APP_TITLE;
        op.message = @"Where is the ClueFinders 4th Grade Adventures CD?\n"
                      "Pick the CD, or a folder holding a copy of it (it has RSC and scripts folders).";
        op.prompt = @"Choose";
        if ([op runModal] != NSModalResponseOK) return 0;
        if (use_root(op.URL.fileSystemRepresentation)) {
            char p[512];
            FILE *f;
            snprintf(p, sizeof p, "%s/cf4.ini", g_save_dir);
            if ((f = fopen(p, "w"))) { fprintf(f, "[CF4]\nDataFolder=%s\n", g_data_root); fclose(f); }
            return 1;
        }
        if (message(@"That folder doesn't hold the game.", @"It needs the RSC and scripts folders from the CD.",
                    @"Try Another Folder", @"Cancel") != NSAlertFirstButtonReturn) return 0;
    }
}

/* ---------- logging ---------- */

void plat_vlog(int level, const char *fmt, va_list ap) {
    (void)level;
    if (!g_logf) return;
    vfprintf(g_logf, fmt, ap);
    fflush(g_logf);   /* only errors are logged unless --log is given, so this is cheap */
}

/* ---------- time ---------- */

u32 plat_ticks_ms(void) { return (u32)((clock_gettime_nsec_np(CLOCK_UPTIME_RAW) - g_t0) / 1000000); }

/* The main loop calls this once a frame: wait until the frame's time is up (so a frame is ~16 ms however
   long its work took), not a further 16 ms. */
void plat_sleep_ms(int ms) {
    static u32 next;
    u32 now = plat_ticks_ms();
    if (ms < 1) ms = 1;
    next += (u32)ms;
    if ((s32)(next - now) > 100 || (s32)(now - next) > 100) next = now + (u32)ms;   /* stalled or first call */
    while (!g_closing && (s32)(next - (now = plat_ticks_ms())) > 0)
        @autoreleasepool { pump([NSDate dateWithTimeIntervalSinceNow:(next - now) / 1000.0]); }
}

/* ---------- audio ---------- */

#define AUD_BUFS 6
#define AUD_FRAMES 768   /* ~35 ms per buffer, ~200 ms in flight: as on Windows */
static AudioQueueRef g_aq;
static pthread_mutex_t g_alock = PTHREAD_MUTEX_INITIALIZER;
static plat_audio_fn g_audio;

static void audio_cb(void *ctx, AudioQueueRef q, AudioQueueBufferRef b) {
    (void)ctx;
    pthread_mutex_lock(&g_alock);
    g_audio(b->mAudioData, AUD_FRAMES);
    pthread_mutex_unlock(&g_alock);
    b->mAudioDataByteSize = AUD_FRAMES * sizeof(s16);
    AudioQueueEnqueueBuffer(q, b, 0, NULL);
}

static void audio_stop(void) {
    if (!g_aq) return;
    AudioQueueStop(g_aq, true);
    AudioQueueDispose(g_aq, true);
    g_aq = NULL;
}

void plat_audio_start(plat_audio_fn fn) {
    AudioStreamBasicDescription f;
    AudioQueueBufferRef b;
    OSStatus err;
    int i;
    g_audio = fn;
    memset(&f, 0, sizeof f);
    f.mSampleRate = 22050;
    f.mFormatID = kAudioFormatLinearPCM;
    f.mFormatFlags = kAudioFormatFlagIsSignedInteger | kAudioFormatFlagIsPacked | kAudioFormatFlagsNativeEndian;
    f.mBytesPerPacket = f.mBytesPerFrame = sizeof(s16);
    f.mFramesPerPacket = f.mChannelsPerFrame = 1;
    f.mBitsPerChannel = 16;
    err = AudioQueueNewOutput(&f, audio_cb, NULL, NULL, NULL, 0, &g_aq);   /* no run loop: the queue's own thread */
    for (i = 0; !err && i < AUD_BUFS; i++)
        if (!(err = AudioQueueAllocateBuffer(g_aq, AUD_FRAMES * sizeof(s16), &b))) audio_cb(NULL, g_aq, b);
    if (!err) err = AudioQueueStart(g_aq, NULL);
    if (err) {
        LOGE("audio: can't open a sound device (error %d), playing without sound\n", (int)err);
        audio_stop();
    }
}

void plat_audio_lock(void) { pthread_mutex_lock(&g_alock); }
void plat_audio_unlock(void) { pthread_mutex_unlock(&g_alock); }

/* ---------- the rest of the interface ---------- */

void plat_text_input(int wanted) { (void)wanted; }   /* a real keyboard is there */
void plat_text_open(void) {}

int plat_init(int argc, char **argv) {
    int i, log_level = 0, fullscreen = 0;
    g_t0 = clock_gettime_nsec_np(CLOCK_UPTIME_RAW);
    g_data_root[0] = 0;
    for (i = 1; i < argc; i++) {
        if (!strcmp(argv[i], "--data") && i + 1 < argc) snprintf(g_data_root, sizeof g_data_root, "%s", argv[++i]);
        else if (!strcmp(argv[i], "--log") && i + 1 < argc) log_level = atoi(argv[++i]);
        else if (!strcmp(argv[i], "--fullscreen")) fullscreen = 1;
    }
    g_log_level = log_level;
    @autoreleasepool {
        NSFileManager *fm = [NSFileManager defaultManager];
        NSString *app = [NSBundle mainBundle].bundlePath;   /* the program's folder when it isn't in a bundle */
        NSURL *sup = [fm URLForDirectory:NSApplicationSupportDirectory inDomain:NSUserDomainMask
                       appropriateForURL:nil create:YES error:nil];
        NSURL *dir = [sup URLByAppendingPathComponent:@"CF4" isDirectory:YES];
        char p[512];

        if ([app.pathExtension isEqualToString:@"app"]) app = app.stringByDeletingLastPathComponent;
        snprintf(g_app_dir, sizeof g_app_dir, "%s", app.fileSystemRepresentation);
        [fm createDirectoryAtURL:dir withIntermediateDirectories:YES attributes:nil error:nil];
        snprintf(g_save_dir, sizeof g_save_dir, "%s", dir ? dir.fileSystemRepresentation : ".");
        snprintf(g_save_file, sizeof g_save_file, "%s/4THADV.DAT", g_save_dir);
        snprintf(p, sizeof p, "%s/cf4.log", g_save_dir);
        g_logf = fopen(p, "w");

        /* the options above are not documents to open */
        [[NSUserDefaults standardUserDefaults] registerDefaults:@{ @"NSTreatUnknownArgumentsAsOpen": @"NO" }];
        [NSApplication sharedApplication];
        NSApp.activationPolicy = NSApplicationActivationPolicyRegular;   /* needed outside a bundle */
        g_delegate = [GameDelegate new];
        NSApp.delegate = g_delegate;
        create_menu();
        [NSApp finishLaunching];
        [NSApp activateIgnoringOtherApps:YES];

        if (!find_data_root() && !pick_data_root()) {
            message(@"The game's files weren't found.",
                    @"Insert the ClueFinders 4th Grade Adventures CD, or copy its RSC and scripts folders next to this "
                     "app, and start it again.", @"OK", nil);
            return 1;
        }
        if (g_logf) { fprintf(g_logf, "data: %s\nsaves: %s\n", g_data_root, g_save_file); fflush(g_logf); }
        if (![[NSBundle mainBundle] objectForInfoDictionaryKey:@"CFBundleIconFile"] &&
            lookup_ci(g_data_root, "4THADV.ICO", p, sizeof p)) {
            NSImage *icon = [[NSImage alloc] initWithContentsOfFile:[fm stringWithFileSystemRepresentation:p length:strlen(p)]];
            if (icon) NSApp.applicationIconImage = icon;
        }
        g_cspace = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
        /* no App Nap: it would slow the clock and the sound down when the window is covered */
        g_activity = [[NSProcessInfo processInfo]
            beginActivityWithOptions:NSActivityUserInitiatedAllowingIdleSystemSleep | NSActivityLatencyCritical
                              reason:@"Playing the game"];
        {
            NSImage *im = [[NSImage alloc] initWithSize:NSMakeSize(16, 16)];
            [im addRepresentation:[[NSBitmapImageRep alloc] initWithBitmapDataPlanes:NULL pixelsWide:16 pixelsHigh:16
                bitsPerSample:8 samplesPerPixel:4 hasAlpha:YES isPlanar:NO colorSpaceName:NSDeviceRGBColorSpace
                bytesPerRow:64 bitsPerPixel:32]];
            memset(((NSBitmapImageRep *)im.representations[0]).bitmapData, 0, 64 * 16);
            g_blank = [[NSCursor alloc] initWithImage:im hotSpot:NSZeroPoint];
        }
        create_window();
        if (fullscreen) [g_window toggleFullScreen:nil];
    }
    return 0;
}

void plat_shutdown(void) {
    audio_stop();
    @autoreleasepool {
        g_engine_cursor = 0;
        update_cursor();
        [g_window orderOut:nil];
        if (g_activity) [[NSProcessInfo processInfo] endActivity:g_activity];
        g_activity = nil;
    }
    if (g_logf) { fclose(g_logf); g_logf = NULL; }
}
