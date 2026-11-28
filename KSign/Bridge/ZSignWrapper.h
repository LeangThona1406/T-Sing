#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// Objective-C++ bridge for integrating `zsign` + OpenSSL Mach-O code signing.
@interface ZSignWrapper : NSObject

+ (BOOL)signAppBundleAtPath:(NSString *)appBundlePath
                    p12Path:(NSString *)p12Path
                p12Password:(NSString *)p12Password
              provisionPath:(NSString *)provisionPath
           bundleIdentifier:(NSString *)bundleIdentifier
                displayName:(NSString *)displayName
                      error:(NSError * _Nullable * _Nullable)error;

@end

NS_ASSUME_NONNULL_END
