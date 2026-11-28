#import "ZSignWrapper.h"
#include "bundle.h"
#include "openssl.h"

@implementation ZSignWrapper

+ (BOOL)signAppBundleAtPath:(NSString *)appBundlePath
                    p12Path:(NSString *)p12Path
                p12Password:(NSString *)p12Password
              provisionPath:(NSString *)provisionPath
           bundleIdentifier:(NSString *)bundleIdentifier
              bundleVersion:(NSString *)bundleVersion
                displayName:(NSString *)displayName
                 dylibPaths:(NSArray<NSString *> *)dylibPaths
                 weakInject:(BOOL)weakInject
            enableDocuments:(BOOL)enableDocuments
           removeExtensions:(BOOL)removeExtensions
             removeWatchApp:(BOOL)removeWatchApp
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

    ZSignAsset zsa;
    if (!zsa.Init("",
                  p12Path.UTF8String,
                  provisionPath.UTF8String,
                  "",
                  p12Password.UTF8String,
                  false,
                  true,
                  false)) {
        if (error) {
            *error = [NSError errorWithDomain:@"com.ksign.zsign"
                                         code:1002
                                     userInfo:@{NSLocalizedDescriptionKey: @"Failed to initialize .p12 certificate or .mobileprovision. Check password and file validity."}];
        }
        return NO;
    }

    std::vector<std::string> vecDylibs;
    for (NSString *path in dylibPaths) {
        vecDylibs.push_back(path.UTF8String);
    }
    std::vector<std::string> vecRemoveDylibs;

    ZBundle bundle;
    bundle.m_bEnableDocuments = enableDocuments;
    bundle.m_bRemoveExtensions = removeExtensions;
    bundle.m_bRemoveWatchApp = removeWatchApp;

    bool ok = bundle.SignFolder(&zsa,
                                appBundlePath.UTF8String,
                                bundleIdentifier.UTF8String,
                                bundleVersion.UTF8String,
                                displayName.UTF8String,
                                vecDylibs,
                                vecRemoveDylibs,
                                true,
                                weakInject,
                                false,
                                false);

    if (!ok) {
        if (error) {
            *error = [NSError errorWithDomain:@"com.ksign.zsign"
                                         code:1003
                                     userInfo:@{NSLocalizedDescriptionKey: @"zsign failed to sign the app bundle."}];
        }
        return NO;
    }

    return YES;
}

@end
