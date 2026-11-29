/* Foundation-generated property-list fixtures for test_platform.
 * This executable runs separately; do not load Foundation in mac_ver(),
 * which must remain usable in a child after fork without exec.
 */
#import <Foundation/Foundation.h>
#include <stdio.h>
#include <string.h>

int main(int argc, char **argv)
{
    if (argc != 3) {
        fprintf(stderr, "Usage: foundation_plist xml|binary valid|missing|wrong-type|empty\n");
        return 2;
    }

    @autoreleasepool {
        NSPropertyListFormat format;
        if (strcmp(argv[1], "xml") == 0) {
            format = NSPropertyListXMLFormat_v1_0;
        }
        else if (strcmp(argv[1], "binary") == 0) {
            format = NSPropertyListBinaryFormat_v1_0;
        }
        else {
            fprintf(stderr, "Unknown property-list format\n");
            return 2;
        }

        NSDictionary *metadata;
        if (strcmp(argv[2], "valid") == 0) {
            metadata = @{@"ProductVersion": @"27.3"};
        }
        else if (strcmp(argv[2], "missing") == 0) {
            metadata = @{};
        }
        else if (strcmp(argv[2], "wrong-type") == 0) {
            metadata = @{@"ProductVersion": @42};
        }
        else if (strcmp(argv[2], "empty") == 0) {
            metadata = @{@"ProductVersion": @""};
        }
        else {
            fprintf(stderr, "Unknown property-list fixture kind\n");
            return 2;
        }

        NSError *error = nil;
        NSData *data = [NSPropertyListSerialization
            dataWithPropertyList:metadata format:format options:0 error:&error];
        if (data == nil) {
            fprintf(stderr, "Foundation property-list serialization failed\n");
            return 1;
        }
        if (fwrite(data.bytes, 1, data.length, stdout) != data.length ||
            fflush(stdout) != 0) {
            fprintf(stderr, "Could not write property-list fixture\n");
            return 1;
        }
    }
    return 0;
}
