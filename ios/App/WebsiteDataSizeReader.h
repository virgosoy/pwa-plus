#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// Aggregated website-data sizes for the default `WKWebsiteDataStore`.
///
/// WebKit returns one record per origin. The reader sums every record so the
/// caller sees one total for the whole shared store.
@interface PWAWebsiteDataMeasurement : NSObject

/// Sum of every record's `_dataSize.totalSize`.
@property (nonatomic, readonly) unsigned long long totalSize;

/// Bytes per WebKit data type string (for example
/// `WKWebsiteDataTypeDiskCache`), summed across records. Types with no bytes
/// are omitted.
@property (nonatomic, readonly, copy) NSDictionary<NSString *, NSNumber *> *bytesByDataType;

- (instancetype)init NS_UNAVAILABLE;

@end

typedef void (^PWAWebsiteDataMeasurementHandler)(PWAWebsiteDataMeasurement * _Nullable measurement);

/// Reads website-data sizes through WebKit's private SPI.
///
/// Builds without `PWA_STORAGE_SPI` compile a stub that always calls
/// `completion` with `nil` and never references private API.
@interface WebsiteDataSizeReader : NSObject

/// Calls `completion` on the main thread. `nil` means the SPI is missing or
/// failed; it never means "zero bytes".
+ (void)fetchWebsiteDataSizeWithCompletion:(PWAWebsiteDataMeasurementHandler)completion
    NS_SWIFT_NAME(fetchWebsiteDataSize(completion:));

- (instancetype)init NS_UNAVAILABLE;

@end

NS_ASSUME_NONNULL_END
