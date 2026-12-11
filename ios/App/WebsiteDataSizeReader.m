#import "WebsiteDataSizeReader.h"

#if PWA_STORAGE_SPI

#import <WebKit/WebKit.h>

// Private SPI declarations. Kept in this file and compiled only for the SPI
// build; the public build below contains no reference to any of these.
@interface WKWebsiteDataStore (PWAStorageSPI)
- (void)_fetchDataRecordsOfTypes:(NSSet<NSString *> *)dataTypes
                     withOptions:(NSUInteger)options
               completionHandler:(void (^)(NSArray<WKWebsiteDataRecord *> *records))completionHandler;
@end

@interface WKWebsiteDataRecord (PWAStorageSPI)
- (nullable id)_dataSize;
@end

@protocol PWAWebsiteDataSize <NSObject>
@property (nonatomic, readonly) unsigned long long totalSize;
- (unsigned long long)sizeOfDataTypes:(NSSet<NSString *> *)dataTypes;
@end

/// `_WKWebsiteDataStoreFetchOptionComputeSizes` from WebKit's private header.
static const NSUInteger PWAWebsiteDataStoreFetchOptionComputeSizes = 1 << 0;

@interface PWAWebsiteDataMeasurement ()
- (instancetype)initWithTotalSize:(unsigned long long)totalSize
                  bytesByDataType:(NSDictionary<NSString *, NSNumber *> *)bytesByDataType;
@end

@implementation PWAWebsiteDataMeasurement

- (instancetype)initWithTotalSize:(unsigned long long)totalSize
                  bytesByDataType:(NSDictionary<NSString *, NSNumber *> *)bytesByDataType
{
    self = [super init];
    if (self) {
        _totalSize = totalSize;
        _bytesByDataType = [bytesByDataType copy];
    }
    return self;
}

@end

@implementation WebsiteDataSizeReader

+ (void)fetchWebsiteDataSizeWithCompletion:(PWAWebsiteDataMeasurementHandler)completion
{
    dispatch_block_t fetch = ^{
        [self fetchDataRecordsWithCompletion:completion];
    };
    // WebKit store access is main-thread only; the Swift provider calls this
    // from a background task.
    if ([NSThread isMainThread]) {
        fetch();
    } else {
        dispatch_async(dispatch_get_main_queue(), fetch);
    }
}

+ (void)fetchDataRecordsWithCompletion:(PWAWebsiteDataMeasurementHandler)completion
{
    WKWebsiteDataStore *store = [WKWebsiteDataStore defaultDataStore];
    SEL fetchSelector = @selector(_fetchDataRecordsOfTypes:withOptions:completionHandler:);
    if (![store respondsToSelector:fetchSelector]
        || ![WKWebsiteDataRecord instancesRespondToSelector:@selector(_dataSize)]) {
        completion(nil);
        return;
    }

    // Resume the Swift continuation exactly once even if WebKit calls the
    // completion handler more than once.
    __block BOOL completed = NO;
    PWAWebsiteDataMeasurementHandler once = ^(PWAWebsiteDataMeasurement * _Nullable measurement) {
        if (completed) {
            return;
        }
        completed = YES;
        completion(measurement);
    };

    [store _fetchDataRecordsOfTypes:[WKWebsiteDataStore allWebsiteDataTypes]
                       withOptions:PWAWebsiteDataStoreFetchOptionComputeSizes
                 completionHandler:^(NSArray<WKWebsiteDataRecord *> *records) {
        once([self measurementForRecords:records]);
    }];
}

/// Returns `nil` when any record lacks a usable size: a partial answer would
/// silently under-count the store, which the sheet would show as a normal
/// number instead of "unavailable".
+ (nullable PWAWebsiteDataMeasurement *)measurementForRecords:(NSArray<WKWebsiteDataRecord *> *)records
{
    if (records.count == 0) {
        return [[PWAWebsiteDataMeasurement alloc] initWithTotalSize:0 bytesByDataType:@{}];
    }

    NSMutableDictionary<NSString *, NSNumber *> *bytesByType = [NSMutableDictionary dictionary];
    unsigned long long totalSize = 0;

    for (WKWebsiteDataRecord *record in records) {
        id<PWAWebsiteDataSize> dataSize = (id)[record _dataSize];
        if (!dataSize
            || ![dataSize respondsToSelector:@selector(totalSize)]
            || ![dataSize respondsToSelector:@selector(sizeOfDataTypes:)]) {
            return nil;
        }
        totalSize += dataSize.totalSize;
        for (NSString *type in record.dataTypes) {
            unsigned long long size = [dataSize sizeOfDataTypes:[NSSet setWithObject:type]];
            if (size == 0) {
                continue;
            }
            bytesByType[type] = @(bytesByType[type].unsignedLongLongValue + size);
        }
    }

    return [[PWAWebsiteDataMeasurement alloc] initWithTotalSize:totalSize
                                                bytesByDataType:bytesByType];
}

@end

#else

@implementation WebsiteDataSizeReader

+ (void)fetchWebsiteDataSizeWithCompletion:(PWAWebsiteDataMeasurementHandler)completion
{
    completion(nil);
}

@end

#endif
