#import "ZSignWrapper.h"

@implementation ZSignWrapper

+ (BOOL)signAppBundleAtPath:(NSString *)appBundlePath
                    p12Path:(NSString *)p12Path
                p12Password:(NSString *)p12Password
              provisionPath:(NSString *)provisionPath
           bundleIdentifier:(NSString *)bundleIdentifier
                displayName:(NSString *)displayName
                      error:(NSError * _Nullable * _Nullable)error {
    NSFileManager *fm = [NSFileManager defaultManager];

    if (![fm fileExistsAtPath:appBundlePath] || ![fm fileExistsAtPath:p12Path] || ![fm fileExistsAtPath:provisionPath]) {
        if (error) {
            *error = [NSError errorWithDomain:@"com.ksign.zsign"
                                         code:1001
                                     userInfo:@{NSLocalizedDescriptionKey: @"Missing app bundle, .p12, or .mobileprovision file."}];
        }
        return NO;
    }

    // Embed the provisioning profile into the .app bundle (standard Apple requirement).
    NSString *embeddedProvisionPath = [appBundlePath stringByAppendingPathComponent:@"embedded.mobileprovision"];
    if ([fm fileExistsAtPath:embeddedProvisionPath]) {
        [fm removeItemAtPath:embeddedProvisionPath error:nil];
    }
    if (![fm copyItemAtPath:provisionPath toPath:embeddedProvisionPath error:error]) {
        return NO;
    }

    // NOTE: Link `zsign` (https://github.com/zhlynn/zsign) + OpenSSL here to perform
    // Mach-O CMS signature generation and _CodeSignature/CodeResources creation.
    // Example call when zsign C++ sources are added:
    //   ZSignAsset asset;
    //   asset.Init(..., p12Path.UTF8String, p12Password.UTF8String, provisionPath.UTF8String);
    //   bool ok = SignFolder(appBundlePath.UTF8String, &asset, bundleIdentifier.UTF8String, ...);

    return YES;
}

@end
