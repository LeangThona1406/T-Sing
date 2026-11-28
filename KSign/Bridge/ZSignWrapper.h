#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// Objective-C++ bridge for `zsign` + OpenSSL Mach-O code signing.
@interface ZSignWrapper : NSObject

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
                      error:(NSError * _Nullable * _Nullable)error;

@end

NS_ASSUME_NONNULL_END
