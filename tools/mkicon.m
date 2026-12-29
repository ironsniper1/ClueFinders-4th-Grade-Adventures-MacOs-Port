/* Makes an .iconset folder (for iconutil) from the game's small .ICO, with square pixels kept sharp.
   Usage: mkicon 4THADV.ICO out.iconset */
#import <Cocoa/Cocoa.h>

int main(int argc, char **argv) {
    @autoreleasepool {
        static const int pts[] = { 16, 32, 128, 256, 512 };
        NSImage *src;
        NSString *out;
        CGImageRef img;
        CGColorSpaceRef cs;
        if (argc != 3 || !(src = [[NSImage alloc] initWithContentsOfFile:@(argv[1])]) ||
            !(img = [src CGImageForProposedRect:NULL context:nil hints:nil])) {
            fprintf(stderr, "usage: mkicon <icon.ico> <out.iconset>\n");
            return 1;
        }
        out = @(argv[2]);
        cs = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
        [[NSFileManager defaultManager] createDirectoryAtPath:out withIntermediateDirectories:YES attributes:nil error:nil];
        for (int i = 0; i < 5; i++) for (int x = 1; x <= 2; x++) {
            size_t n = (size_t)(pts[i] * x);
            CGContextRef c = CGBitmapContextCreate(NULL, n, n, 8, 0, cs, (CGBitmapInfo)kCGImageAlphaPremultipliedLast);
            CGImageRef r;
            NSData *png;
            CGContextSetInterpolationQuality(c, n < CGImageGetWidth(img) ? kCGInterpolationHigh : kCGInterpolationNone);
            CGContextDrawImage(c, CGRectMake(0, 0, n, n), img);
            r = CGBitmapContextCreateImage(c);
            png = [[[NSBitmapImageRep alloc] initWithCGImage:r] representationUsingType:NSBitmapImageFileTypePNG properties:@{}];
            if (![png writeToFile:[out stringByAppendingFormat:@"/icon_%dx%d%s.png", pts[i], pts[i], x == 2 ? "@2x" : ""]
                       atomically:YES]) return 1;
            CGImageRelease(r);
            CGContextRelease(c);
        }
    }
    return 0;
}
