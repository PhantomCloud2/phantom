#import <CommonCrypto/CommonDigest.h>
#import <Foundation/Foundation.h>
#import <SystemConfiguration/SystemConfiguration.h>
#include <arpa/inet.h>
#include <dlfcn.h>
#include <errno.h>
#include <fcntl.h>
#include <ifaddrs.h>
#include <mach-o/dyld.h>
#include <signal.h>
#include <stdatomic.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <sys/stat.h>
#include <sys/time.h>
#include <sys/un.h>
#include <unistd.h>

// Minimal Dart API DL structures matching phantom-core/bridge/include (v2.3)
#define HELPER_DART_API_DL_MAJOR_VERSION 2
#define HELPER_DART_API_DL_MINOR_VERSION 3

typedef int64_t Dart_Port_DL;

typedef enum {
  Dart_CObject_kNull = 0,
  Dart_CObject_kBool,
  Dart_CObject_kInt32,
  Dart_CObject_kInt64,
  Dart_CObject_kDouble,
  Dart_CObject_kString,
} Dart_CObject_Type;

typedef struct _Dart_CObject {
  Dart_CObject_Type type;
  union {
    bool as_bool;
    int32_t as_int32;
    int64_t as_int64;
    double as_double;
    const char *as_string;
  } value;
} Dart_CObject;

typedef struct {
  const char *name;
  void (*function)(void);
} DartApiEntry;

typedef struct {
  const int major;
  const int minor;
  const DartApiEntry *const functions;
} DartApi;

static const int64_t kPortStatus = 1;
static const int64_t kPortStats = 2;
static const int64_t kPortGroups = 5;
static const int64_t kPortActiveGroups = 13;

static const int32_t kCmdStats = 1;
static const int32_t kCmdGroups = 5;
static const int32_t kCmdActiveGroups = 13;

typedef void (*FnSetupOnce)(void *api);
typedef char *(*FnSetup)(const char *baseDir, const char *workingDir,
                         const char *tempDir, int64_t statusPort, bool debug);
typedef char *(*FnStart)(const char *config, bool disableMemoryLimit);
typedef char *(*FnStop)(void);
typedef char *(*FnRestart)(const char *config, bool disableMemoryLimit);
typedef char *(*FnReload)(const char *config, bool disableMemoryLimit);
typedef char *(*FnStartCommandClient)(int32_t command, int64_t port);
typedef char *(*FnStopCommandClient)(int32_t command);
typedef char *(*FnSelectOutbound)(const char *groupTag, const char *outboundTag);
typedef char *(*FnUrlTest)(const char *groupTag);
typedef void (*FnFreeString)(char *ptr);

static NSString *gSocketPath = nil;
static NSString *gDylibPath = nil;
static NSString *gBaseDir = nil;
static NSString *gWorkingDir = nil;
static NSString *gTempDir = nil;

static NSString *gHelperSha256 = @"";
static NSString *gDylibSha256 = @"";

static void *gLibHandle = NULL;
static FnSetupOnce gFnSetupOnce = NULL;
static FnSetup gFnSetup = NULL;
static FnStart gFnStart = NULL;
static FnStop gFnStop = NULL;
static FnRestart gFnRestart = NULL;
static FnReload gFnReload = NULL;
static FnStartCommandClient gFnStartCommandClient = NULL;
static FnStopCommandClient gFnStopCommandClient = NULL;
static FnSelectOutbound gFnSelectOutbound = NULL;
static FnUrlTest gFnUrlTest = NULL;
static FnFreeString gFnFreeString = NULL;

static dispatch_queue_t gCoreQueue = nil;
static dispatch_queue_t gStateQueue = nil;
static dispatch_queue_t gDnsQueue = nil;
static dispatch_queue_t gCommandQueue = nil;
static int gListenFd = -1;
static _Atomic bool gCoreRunning = false;
static _Atomic bool gExiting = false;
static int gControlOwnerFd = -1;
static SCDynamicStoreRef gDnsStore = NULL;
static NSString *gDnsKey = nil;

@interface HelperClientConn : NSObject
@property(nonatomic, assign) int fd;
@property(nonatomic, strong) NSMutableData *readBuffer;
@property(nonatomic, strong) NSMutableSet<NSString *> *subscriptions;
@property(nonatomic, strong) dispatch_queue_t writeQueue;
@property(atomic, assign) BOOL closed;
@end

@implementation HelperClientConn
- (instancetype)initWithFd:(int)fd {
  self = [super init];
  if (self) {
    _fd = fd;
    _readBuffer = [NSMutableData data];
    _subscriptions = [NSMutableSet set];
    _writeQueue = dispatch_queue_create("com.phantom.helper.clientWrite", DISPATCH_QUEUE_SERIAL);
    _closed = NO;
  }
  return self;
}
@end

static NSMutableDictionary<NSNumber *, HelperClientConn *> *gClients = nil;

static NSString *Sha256OfFile(NSString *path) {
  if (path.length == 0) return @"";
  int fd = open(path.UTF8String, O_RDONLY);
  if (fd < 0) return @"";

  CC_SHA256_CTX ctx;
  CC_SHA256_Init(&ctx);
  uint8_t buf[65536];
  while (true) {
    ssize_t n = read(fd, buf, sizeof(buf));
    if (n > 0) {
      CC_SHA256_Update(&ctx, buf, (CC_LONG)n);
    } else if (n == 0) {
      break;
    } else if (errno != EINTR) {
      close(fd);
      return @"";
    }
  }
  close(fd);

  unsigned char digest[CC_SHA256_DIGEST_LENGTH];
  CC_SHA256_Final(digest, &ctx);
  NSMutableString *hex = [NSMutableString stringWithCapacity:CC_SHA256_DIGEST_LENGTH * 2];
  for (int i = 0; i < CC_SHA256_DIGEST_LENGTH; i++) {
    [hex appendFormat:@"%02x", digest[i]];
  }
  return hex;
}

static NSString *CurrentExecutablePath(void) {
  uint32_t size = 0;
  _NSGetExecutablePath(NULL, &size);
  if (size == 0) return @"";
  char *buf = malloc(size);
  if (!buf) return @"";
  NSString *result = @"";
  if (_NSGetExecutablePath(buf, &size) == 0) {
    result = [NSString stringWithUTF8String:buf] ?: @"";
  }
  free(buf);
  return result;
}

static NSString *ConsumeCoreString(char *ptr) {
  if (ptr == NULL) return @"";
  NSString *str = [NSString stringWithUTF8String:ptr] ?: @"";
  if (gFnFreeString != NULL) {
    gFnFreeString(ptr);
  }
  return str;
}

static void SendLineToClient(HelperClientConn *client, NSDictionary *payload) {
  if (!client || client.closed) return;
  NSError *err = nil;
  NSData *jsonData = [NSJSONSerialization dataWithJSONObject:payload options:0 error:&err];
  if (!jsonData || err) return;
  NSMutableData *lineData = [jsonData mutableCopy];
  [lineData appendBytes:"\n" length:1];

  dispatch_async(client.writeQueue, ^{
    if (client.closed) return;
    const uint8_t *bytes = lineData.bytes;
    NSUInteger remaining = lineData.length;
    NSUInteger offset = 0;
    while (remaining > 0) {
      ssize_t written = write(client.fd, bytes + offset, remaining);
      if (written <= 0) {
        if (written < 0 && errno == EINTR) continue;
        break;
      }
      offset += (NSUInteger)written;
      remaining -= (NSUInteger)written;
    }
  });
}

static NSString *ChannelNameForPort(int64_t portId) {
  switch (portId) {
    case kPortStatus:
      return @"status";
    case kPortStats:
      return @"stats";
    case kPortGroups:
      return @"groups";
    case kPortActiveGroups:
      return @"activeGroups";
    default:
      return nil;
  }
}

static void BroadcastPortEvent(int64_t portId, NSString *payload) {
  NSString *channel = ChannelNameForPort(portId);
  if (!channel || !payload) return;

  dispatch_async(gStateQueue, ^{
    NSDictionary *event = @{
      @"type" : @"event",
      @"channel" : channel,
      @"data" : payload,
    };
    for (HelperClientConn *client in gClients.allValues) {
      if ([channel isEqualToString:@"status"] || [client.subscriptions containsObject:channel]) {
        SendLineToClient(client, event);
      }
    }
  });
}

static bool HelperPostCObject(Dart_Port_DL port_id, Dart_CObject *message) {
  if (message == NULL || message->type != Dart_CObject_kString ||
      message->value.as_string == NULL) {
    return false;
  }
  NSString *payload = [NSString stringWithUTF8String:message->value.as_string];
  if (payload == nil) {
    return false;
  }
  BroadcastPortEvent(port_id, payload);
  return true;
}

static const DartApiEntry kDartApiEntries[] = {
  {"Dart_PostCObject", (void (*)(void))HelperPostCObject},
  {NULL, NULL},
};

static const DartApi kDartApi = {
  HELPER_DART_API_DL_MAJOR_VERSION,
  HELPER_DART_API_DL_MINOR_VERSION,
  kDartApiEntries,
};

static BOOL EnsureDylibLoaded(NSString **errorOut) {
  if (gLibHandle != NULL) return YES;

  gLibHandle = dlopen(gDylibPath.UTF8String, RTLD_NOW | RTLD_LOCAL);
  if (gLibHandle == NULL) {
    if (errorOut) {
      *errorOut = [NSString stringWithFormat:@"dlopen failed: %s", dlerror() ?: "unknown"];
    }
    return NO;
  }

  gFnSetupOnce = (FnSetupOnce)dlsym(gLibHandle, "setupOnce");
  gFnSetup = (FnSetup)dlsym(gLibHandle, "setup");
  gFnStart = (FnStart)dlsym(gLibHandle, "start");
  gFnStop = (FnStop)dlsym(gLibHandle, "stop");
  gFnRestart = (FnRestart)dlsym(gLibHandle, "restart");
  gFnReload = (FnReload)dlsym(gLibHandle, "reload");
  gFnStartCommandClient = (FnStartCommandClient)dlsym(gLibHandle, "startCommandClient");
  gFnStopCommandClient = (FnStopCommandClient)dlsym(gLibHandle, "stopCommandClient");
  gFnSelectOutbound = (FnSelectOutbound)dlsym(gLibHandle, "selectOutbound");
  gFnUrlTest = (FnUrlTest)dlsym(gLibHandle, "urlTest");
  gFnFreeString = (FnFreeString)dlsym(gLibHandle, "freeString");

  if (!gFnSetupOnce || !gFnSetup || !gFnStart || !gFnStop || !gFnRestart ||
      !gFnStartCommandClient || !gFnStopCommandClient || !gFnSelectOutbound || !gFnUrlTest) {
    if (errorOut) {
      *errorOut = @"Required symbols missing in libcore.dylib";
    }
    dlclose(gLibHandle);
    gLibHandle = NULL;
    return NO;
  }

  gFnSetupOnce((void *)&kDartApi);
  return YES;
}

static int32_t CommandForChannel(NSString *channel, int64_t *portOut) {
  if ([channel isEqualToString:@"stats"]) {
    if (portOut) *portOut = kPortStats;
    return kCmdStats;
  }
  if ([channel isEqualToString:@"groups"]) {
    if (portOut) *portOut = kPortGroups;
    return kCmdGroups;
  }
  if ([channel isEqualToString:@"activeGroups"]) {
    if (portOut) *portOut = kPortActiveGroups;
    return kCmdActiveGroups;
  }
  return -1;
}

static NSUInteger SubscriberCountForChannelLocked(NSString *channel) {
  NSUInteger count = 0;
  for (HelperClientConn *client in gClients.allValues) {
    if ([client.subscriptions containsObject:channel]) {
      count++;
    }
  }
  return count;
}

static void StopAllCommandClientsOnCoreQueue(void) {
  if (!gLibHandle || !gFnStopCommandClient) return;
  for (NSNumber *cmdNum in @[ @(kCmdStats), @(kCmdGroups), @(kCmdActiveGroups) ]) {
    ConsumeCoreString(gFnStopCommandClient(cmdNum.intValue));
  }
}

static void FlushMacosDnsCache(void) {
  dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
    @autoreleasepool {
      NSTask *task = [[NSTask alloc] init];
      task.executableURL = [NSURL fileURLWithPath:@"/usr/bin/dscacheutil"];
      task.arguments = @[ @"-flushcache" ];
      NSError *err = nil;
      if ([task launchAndReturnError:&err]) {
        [task waitUntilExit];
      }
    }
  });
}

static NSString *TunServiceIdFromSocketPath(NSString *socketPath) {
  NSString *base = [[socketPath lastPathComponent] stringByDeletingPathExtension];
  if (base.length == 0) {
    base = @"com.phantom.helper";
  }
  return [base stringByAppendingString:@".tun"];
}

static NSArray<NSString *> *StringsFromScalarOrArray(id value) {
  NSMutableArray<NSString *> *result = [NSMutableArray array];
  if ([value isKindOfClass:[NSString class]]) {
    NSString *str = (NSString *)value;
    if (str.length > 0) [result addObject:str];
  } else if ([value isKindOfClass:[NSArray class]]) {
    for (id item in (NSArray *)value) {
      if ([item isKindOfClass:[NSString class]] && [(NSString *)item length] > 0) {
        [result addObject:item];
      }
    }
  }
  return result;
}

static BOOL ExtractTunIpv4InfoFromConfig(NSString *configJson,
                                          NSString *__autoreleasing *localIpOut,
                                          NSArray<NSString *> *__autoreleasing *dnsServersOut) {
  if (configJson.length == 0) return NO;
  NSData *data = [configJson dataUsingEncoding:NSUTF8StringEncoding];
  if (!data) return NO;
  id obj = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
  if (![obj isKindOfClass:[NSDictionary class]]) return NO;

  id inboundsObj = ((NSDictionary *)obj)[@"inbounds"];
  if (![inboundsObj isKindOfClass:[NSArray class]]) return NO;

  NSDictionary *tunInbound = nil;
  for (id item in (NSArray *)inboundsObj) {
    if ([item isKindOfClass:[NSDictionary class]] &&
        [item[@"type"] isKindOfClass:[NSString class]] &&
        [item[@"type"] isEqualToString:@"tun"]) {
      tunInbound = (NSDictionary *)item;
      break;
    }
  }
  if (!tunInbound) return NO;
  if ([tunInbound[@"dns_mode"] isKindOfClass:[NSString class]] &&
      [tunInbound[@"dns_mode"] isEqualToString:@"disabled"]) {
    return NO;
  }

  NSString *localIp = nil;
  NSString *computedDnsIp = nil;
  for (NSString *cidr in StringsFromScalarOrArray(tunInbound[@"address"])) {
    NSArray<NSString *> *parts = [cidr componentsSeparatedByString:@"/"];
    NSString *ipPart = parts.firstObject;
    if (ipPart.length == 0) continue;

    struct in_addr addr;
    if (inet_pton(AF_INET, ipPart.UTF8String, &addr) != 1) {
      continue;
    }
    localIp = ipPart;
    if (parts.count >= 2) {
      long prefixLen = strtol([parts[1] UTF8String], NULL, 10);
      if (prefixLen >= 0 && prefixLen < 32) {
        uint32_t hostAddr = ntohl(addr.s_addr);
        uint32_t mask = prefixLen == 0 ? 0 : (~0u << (32 - prefixLen));
        uint32_t nextHost = hostAddr + 1;
        if ((nextHost & mask) == (hostAddr & mask)) {
          struct in_addr nextAddr;
          nextAddr.s_addr = htonl(nextHost);
          char buf[INET_ADDRSTRLEN] = {0};
          if (inet_ntop(AF_INET, &nextAddr, buf, sizeof(buf)) != NULL) {
            computedDnsIp = [NSString stringWithUTF8String:buf];
          }
        }
      }
    }
    break;
  }

  NSArray<NSString *> *explicitDns = StringsFromScalarOrArray(tunInbound[@"dns_address"]);
  NSArray<NSString *> *dnsServers = nil;
  if (explicitDns.count > 0) {
    dnsServers = explicitDns;
  } else if (computedDnsIp.length > 0) {
    dnsServers = @[ computedDnsIp ];
  } else {
    dnsServers = @[ @"172.19.0.2" ];
  }

  if (localIpOut) *localIpOut = localIp;
  if (dnsServersOut) *dnsServersOut = dnsServers;
  return YES;
}

static NSString *FindUtunInterfaceForIpv4(NSString *ipv4Addr) {
  if (ipv4Addr.length == 0) return nil;
  struct in_addr targetAddr;
  if (inet_pton(AF_INET, ipv4Addr.UTF8String, &targetAddr) != 1) {
    return nil;
  }

  struct ifaddrs *ifap = NULL;
  if (getifaddrs(&ifap) != 0 || ifap == NULL) {
    return nil;
  }

  NSString *matched = nil;
  for (struct ifaddrs *ifa = ifap; ifa != NULL; ifa = ifa->ifa_next) {
    if (!ifa->ifa_name || !ifa->ifa_addr) continue;
    if (strncmp(ifa->ifa_name, "utun", 4) != 0) continue;
    if (ifa->ifa_addr->sa_family != AF_INET) continue;
    struct sockaddr_in *sin = (struct sockaddr_in *)ifa->ifa_addr;
    if (sin->sin_addr.s_addr == targetAddr.s_addr) {
      matched = [NSString stringWithUTF8String:ifa->ifa_name];
      break;
    }
  }
  freeifaddrs(ifap);
  return matched;
}

static void ClearTunDns(BOOL flushCache) {
  __block BOOL hadKey = NO;
  dispatch_sync(gDnsQueue, ^{
    hadKey = (gDnsKey.length > 0);
    if (gDnsStore != NULL) {
      CFRelease(gDnsStore);
      gDnsStore = NULL;
    }
    gDnsKey = nil;
  });
  if (flushCache && hadKey) {
    FlushMacosDnsCache();
  }
}

static void ApplyTunDnsOnCoreQueue(NSString *configJson) {
  NSString *localIp = nil;
  NSArray<NSString *> *dnsServers = nil;
  if (!ExtractTunIpv4InfoFromConfig(configJson, &localIp, &dnsServers) || dnsServers.count == 0) {
    ClearTunDns(YES);
    return;
  }

  SCDynamicStoreRef store = SCDynamicStoreCreate(kCFAllocatorDefault,
                                                 CFSTR("com.phantom.helper.tun.dns"),
                                                 NULL,
                                                 NULL);
  if (store == NULL) {
    fprintf(stderr, "SCDynamicStoreCreate failed: %s\n", SCErrorString(SCError()));
    ClearTunDns(YES);
    return;
  }

  NSString *serviceId = TunServiceIdFromSocketPath(gSocketPath);
  NSString *key = [NSString stringWithFormat:@"State:/Network/Service/%@/DNS", serviceId];

  NSMutableDictionary *dnsDict = [NSMutableDictionary dictionaryWithDictionary:@{
    @"ServerAddresses" : dnsServers,
    @"SupplementalMatchDomains" : @[ @"" ],
    @"SupplementalMatchDomainsNoSearch" : @1,
    @"SupplementalMatchOrders" : @[ @1000 ],
    @"SearchOrder" : @1000,
  }];
  NSString *utunName = FindUtunInterfaceForIpv4(localIp);
  if (utunName.length > 0) {
    dnsDict[@"InterfaceName"] = utunName;
  }

  __block BOOL hadPreviousDns = NO;
  __block BOOL applied = NO;
  dispatch_sync(gDnsQueue, ^{
    hadPreviousDns = (gDnsKey.length > 0);
    if (gDnsStore != NULL) {
      CFRelease(gDnsStore);
      gDnsStore = NULL;
    }
    gDnsKey = nil;

    SCDynamicStoreRemoveValue(store, (__bridge CFStringRef)key);
    if (SCDynamicStoreAddTemporaryValue(store,
                                        (__bridge CFStringRef)key,
                                        (__bridge CFDictionaryRef)dnsDict)) {
      gDnsStore = store;
      gDnsKey = key;
      applied = YES;
    } else {
      fprintf(stderr, "SCDynamicStoreAddTemporaryValue failed for %s: %s\n",
              key.UTF8String, SCErrorString(SCError()));
      CFRelease(store);
    }
  });

  if (applied) {
    fprintf(stderr, "Applied temporary TUN DNS %s -> %s (iface=%s)\n",
            key.UTF8String,
            [dnsServers componentsJoinedByString:@","].UTF8String,
            utunName ? utunName.UTF8String : "none");
    FlushMacosDnsCache();
  } else if (hadPreviousDns) {
    FlushMacosDnsCache();
  }
}

static NSString *StopCoreOnCoreQueue(void) {
  ClearTunDns(YES);
  if (!gLibHandle || !gFnStop) {
    atomic_store(&gCoreRunning, false);
    return @"";
  }
  StopAllCommandClientsOnCoreQueue();
  NSString *err = @"";
  if (atomic_load(&gCoreRunning)) {
    err = ConsumeCoreString(gFnStop());
    atomic_store(&gCoreRunning, false);
  }
  return err;
}

static void EnsureDirectoriesExist(void) {
  NSFileManager *fm = [NSFileManager defaultManager];
  for (NSString *dir in @[ gBaseDir, gWorkingDir, gTempDir ]) {
    if (dir.length > 0 && ![fm fileExistsAtPath:dir]) {
      [fm createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:nil];
    }
  }
}

static NSNumber *JsonBool(BOOL value) { return value ? @YES : @NO; }

static void SendResponse(HelperClientConn *client, NSString *reqId, BOOL ok, NSString *error) {
  SendLineToClient(client, @{
    @"type" : @"response",
    @"id" : reqId ?: @"",
    @"ok" : JsonBool(ok),
    @"error" : error ?: @"",
  });
}

static void HandleRequest(HelperClientConn *client, NSDictionary *req) {
  NSString *reqId = [req[@"id"] isKindOfClass:[NSString class]] ? req[@"id"] : @"";
  NSString *cmd = [req[@"cmd"] isKindOfClass:[NSString class]] ? req[@"cmd"] : @"";

  if ([cmd isEqualToString:@"ping"]) {
    SendLineToClient(client, @{
      @"type" : @"response",
      @"id" : reqId,
      @"ok" : @YES,
      @"helperSha256" : gHelperSha256 ?: @"",
      @"dylibSha256" : gDylibSha256 ?: @"",
      @"running" : JsonBool(atomic_load(&gCoreRunning)),
    });
    return;
  }

  if ([cmd isEqualToString:@"subscribe"] || [cmd isEqualToString:@"unsubscribe"]) {
    NSString *channel = [req[@"channel"] isKindOfClass:[NSString class]] ? req[@"channel"] : @"";
    int64_t port = 0;
    int32_t command = CommandForChannel(channel, &port);
    if (command < 0) {
      SendResponse(client, reqId, NO, @"Invalid subscription channel");
      return;
    }

    BOOL isSub = [cmd isEqualToString:@"subscribe"];
    dispatch_async(gStateQueue, ^{
      NSUInteger beforeCount = SubscriberCountForChannelLocked(channel);
      if (isSub) {
        [client.subscriptions addObject:channel];
      } else {
        [client.subscriptions removeObject:channel];
      }
      NSUInteger afterCount = SubscriberCountForChannelLocked(channel);

      BOOL needStart = isSub && beforeCount == 0 && afterCount > 0;
      BOOL needStop = !isSub && beforeCount > 0 && afterCount == 0;

      dispatch_async(gCoreQueue, ^{
        NSString *err = @"";
        if (gLibHandle != NULL) {
          if (needStart && atomic_load(&gCoreRunning)) {
            err = ConsumeCoreString(gFnStartCommandClient(command, port));
          } else if (needStop) {
            ConsumeCoreString(gFnStopCommandClient(command));
          }
        }
        SendResponse(client, reqId, err.length == 0, err);
      });
    });
    return;
  }

  if ([cmd isEqualToString:@"selectOutbound"] || [cmd isEqualToString:@"urlTest"]) {
    dispatch_async(gCommandQueue, ^{
      if (!atomic_load(&gCoreRunning) || gLibHandle == NULL) {
        SendResponse(client, reqId, NO, @"Core is not running");
        return;
      }
      if ([cmd isEqualToString:@"selectOutbound"]) {
        NSString *groupTag =
            [req[@"groupTag"] isKindOfClass:[NSString class]] ? req[@"groupTag"] : @"";
        NSString *outboundTag =
            [req[@"outboundTag"] isKindOfClass:[NSString class]] ? req[@"outboundTag"] : @"";
        NSString *err = ConsumeCoreString(
            gFnSelectOutbound(groupTag.UTF8String, outboundTag.UTF8String));
        SendResponse(client, reqId, err.length == 0, err);
      } else {
        NSString *groupTag =
            [req[@"groupTag"] isKindOfClass:[NSString class]] ? req[@"groupTag"] : @"";
        NSString *err = ConsumeCoreString(gFnUrlTest(groupTag.UTF8String));
        SendResponse(client, reqId, err.length == 0, err);
      }
    });
    return;
  }

  dispatch_async(gCoreQueue, ^{
    NSString *loadErr = nil;
    if (!EnsureDylibLoaded(&loadErr)) {
      SendResponse(client, reqId, NO, loadErr ?: @"Failed to load libcore.dylib");
      return;
    }

    if ([cmd isEqualToString:@"setup"]) {
      EnsureDirectoriesExist();
      BOOL debug = [req[@"debug"] respondsToSelector:@selector(boolValue)]
                       ? [req[@"debug"] boolValue]
                       : NO;
      NSString *err = ConsumeCoreString(
          gFnSetup(gBaseDir.UTF8String, gWorkingDir.UTF8String, gTempDir.UTF8String,
                   kPortStatus, debug));
      SendResponse(client, reqId, err.length == 0, err);
      return;
    }

    if ([cmd isEqualToString:@"start"]) {
      NSString *config = [req[@"config"] isKindOfClass:[NSString class]] ? req[@"config"] : @"";
      BOOL disableMemoryLimit =
          [req[@"disableMemoryLimit"] respondsToSelector:@selector(boolValue)]
              ? [req[@"disableMemoryLimit"] boolValue]
              : NO;
      if (atomic_load(&gCoreRunning)) {
        StopCoreOnCoreQueue();
      }
      NSString *err = ConsumeCoreString(gFnStart(config.UTF8String, disableMemoryLimit));
      BOOL ok = (err.length == 0);
      atomic_store(&gCoreRunning, ok);
      __block BOOL orphaned = NO;
      dispatch_sync(gStateQueue, ^{
        if (ok && client.closed) {
          orphaned = YES;
          gControlOwnerFd = -1;
        } else {
          gControlOwnerFd = ok ? client.fd : -1;
        }
      });
      if (orphaned) {
        StopCoreOnCoreQueue();
        return;
      }
      if (ok) {
        ApplyTunDnsOnCoreQueue(config);
      }
      SendResponse(client, reqId, ok, err);
      return;
    }

    if ([cmd isEqualToString:@"stop"]) {
      NSString *err = StopCoreOnCoreQueue();
      dispatch_sync(gStateQueue, ^{
        gControlOwnerFd = -1;
      });
      SendResponse(client, reqId, err.length == 0, err);
      return;
    }

    if ([cmd isEqualToString:@"restart"]) {
      NSString *config = [req[@"config"] isKindOfClass:[NSString class]] ? req[@"config"] : @"";
      BOOL disableMemoryLimit =
          [req[@"disableMemoryLimit"] respondsToSelector:@selector(boolValue)]
              ? [req[@"disableMemoryLimit"] boolValue]
              : NO;
      FnRestart fn = gFnReload != NULL ? gFnReload : gFnRestart;
      NSString *err = ConsumeCoreString(fn(config.UTF8String, disableMemoryLimit));
      BOOL ok = (err.length == 0);
      if (ok) {
        __block BOOL orphaned = NO;
        dispatch_sync(gStateQueue, ^{
          if (client.closed) {
            orphaned = YES;
            if (gControlOwnerFd == client.fd) {
              gControlOwnerFd = -1;
            }
          } else {
            gControlOwnerFd = client.fd;
          }
        });
        if (orphaned) {
          StopCoreOnCoreQueue();
          return;
        }
        ApplyTunDnsOnCoreQueue(config);
      } else {
        atomic_store(&gCoreRunning, false);
        ClearTunDns(YES);
        dispatch_sync(gStateQueue, ^{
          if (gControlOwnerFd == client.fd) {
            gControlOwnerFd = -1;
          }
        });
      }
      SendResponse(client, reqId, ok, err);
      return;
    }

    SendResponse(client, reqId, NO, [NSString stringWithFormat:@"Unknown command: %@", cmd]);
  });
}

static void CloseClient(HelperClientConn *client) {
  dispatch_async(gStateQueue, ^{
    if (client.closed) return;
    client.closed = YES;
    [gClients removeObjectForKey:@(client.fd)];

    BOOL wasControlOwner = (gControlOwnerFd == client.fd);
    if (wasControlOwner) {
      gControlOwnerFd = -1;
    }

    NSMutableArray<NSString *> *channelsToStop = [NSMutableArray array];
    for (NSString *channel in client.subscriptions) {
      if (SubscriberCountForChannelLocked(channel) == 0) {
        [channelsToStop addObject:channel];
      }
    }
    [client.subscriptions removeAllObjects];

    dispatch_async(client.writeQueue, ^{
      close(client.fd);
    });

    if (wasControlOwner && atomic_load(&gCoreRunning)) {
      ClearTunDns(YES);
      dispatch_async(gCoreQueue, ^{
        __block BOOL stillUnowned = NO;
        dispatch_sync(gStateQueue, ^{
          stillUnowned = (gControlOwnerFd == -1);
        });
        if (stillUnowned) {
          StopCoreOnCoreQueue();
        }
      });
    } else if (channelsToStop.count > 0) {
      dispatch_async(gCoreQueue, ^{
        if (!gLibHandle || !gFnStopCommandClient) return;
        for (NSString *channel in channelsToStop) {
          int32_t command = CommandForChannel(channel, NULL);
          if (command >= 0) {
            ConsumeCoreString(gFnStopCommandClient(command));
          }
        }
      });
    }
  });
}

static void StartClientReader(HelperClientConn *client) {
  dispatch_queue_t readQueue =
      dispatch_queue_create("com.phantom.helper.clientRead", DISPATCH_QUEUE_SERIAL);
  dispatch_source_t source =
      dispatch_source_create(DISPATCH_SOURCE_TYPE_READ, (uintptr_t)client.fd, 0, readQueue);

  dispatch_source_set_event_handler(source, ^{
    uint8_t buf[16384];
    ssize_t n = read(client.fd, buf, sizeof(buf));
    if (n <= 0) {
      if (n < 0 && (errno == EINTR || errno == EAGAIN)) {
        return;
      }
      dispatch_source_cancel(source);
      return;
    }

    if (client.readBuffer.length + (NSUInteger)n > 16 * 1024 * 1024) {
      dispatch_source_cancel(source);
      return;
    }
    [client.readBuffer appendBytes:buf length:(NSUInteger)n];
    const uint8_t *bytes = client.readBuffer.bytes;
    NSUInteger totalLen = client.readBuffer.length;
    NSUInteger offset = 0;
    while (offset < totalLen) {
      const uint8_t *nl = memchr(bytes + offset, '\n', totalLen - offset);
      if (nl == NULL) break;
      NSUInteger lineLen = (NSUInteger)(nl - (bytes + offset));
      if (lineLen > 0) {
        NSData *lineData = [NSData dataWithBytesNoCopy:(void *)(bytes + offset)
                                                length:lineLen
                                          freeWhenDone:NO];
        @autoreleasepool {
          id obj = [NSJSONSerialization JSONObjectWithData:lineData options:0 error:nil];
          if ([obj isKindOfClass:[NSDictionary class]]) {
            HandleRequest(client, (NSDictionary *)obj);
          }
        }
      }
      offset += lineLen + 1;
    }
    if (offset > 0) {
      [client.readBuffer replaceBytesInRange:NSMakeRange(0, offset)
                                   withBytes:NULL
                                      length:0];
    }
  });

  dispatch_source_set_cancel_handler(source, ^{
    CloseClient(client);
  });

  dispatch_resume(source);
}

static void CleanupAndExit(int code) {
  if (atomic_exchange(&gExiting, true)) return;
  ClearTunDns(YES);
  if (gCoreQueue) {
    dispatch_semaphore_t done = dispatch_semaphore_create(0);
    dispatch_async(gCoreQueue, ^{
      StopCoreOnCoreQueue();
      dispatch_semaphore_signal(done);
    });
    dispatch_semaphore_wait(done, dispatch_time(DISPATCH_TIME_NOW, 3 * NSEC_PER_SEC));
  }
  if (gListenFd >= 0) {
    close(gListenFd);
    gListenFd = -1;
  }
  if (gSocketPath.length > 0) {
    unlink(gSocketPath.UTF8String);
  }
  _exit(code);
}

static BOOL ParseArgs(int argc, const char *argv[]) {
  for (int i = 1; i < argc; i++) {
    NSString *arg = [NSString stringWithUTF8String:argv[i]];
    if (i + 1 >= argc) break;
    NSString *val = [NSString stringWithUTF8String:argv[i + 1]];
    if ([arg isEqualToString:@"--socket"]) {
      gSocketPath = val;
      i++;
    } else if ([arg isEqualToString:@"--dylib"]) {
      gDylibPath = val;
      i++;
    } else if ([arg isEqualToString:@"--base-dir"]) {
      gBaseDir = val;
      i++;
    } else if ([arg isEqualToString:@"--working-dir"]) {
      gWorkingDir = val;
      i++;
    } else if ([arg isEqualToString:@"--temp-dir"]) {
      gTempDir = val;
      i++;
    }
  }
  return gSocketPath.length > 0 && gDylibPath.length > 0 && gBaseDir.length > 0 &&
         gWorkingDir.length > 0 && gTempDir.length > 0;
}

int main(int argc, const char *argv[]) {
  @autoreleasepool {
    signal(SIGPIPE, SIG_IGN);

    if (!ParseArgs(argc, argv)) {
      fprintf(stderr,
              "Usage: tunnel-helper --socket <path> --dylib <path> "
              "--base-dir <dir> --working-dir <dir> --temp-dir <dir>\n");
      return 1;
    }

    gCoreQueue = dispatch_queue_create("com.phantom.helper.core", DISPATCH_QUEUE_SERIAL);
    gStateQueue = dispatch_queue_create("com.phantom.helper.state", DISPATCH_QUEUE_SERIAL);
    gDnsQueue = dispatch_queue_create("com.phantom.helper.dns", DISPATCH_QUEUE_SERIAL);
    gCommandQueue = dispatch_queue_create("com.phantom.helper.command", DISPATCH_QUEUE_CONCURRENT);
    gClients = [NSMutableDictionary dictionary];

    gHelperSha256 = Sha256OfFile(CurrentExecutablePath());
    gDylibSha256 = Sha256OfFile(gDylibPath);

    EnsureDirectoriesExist();

    // Ensure parent directory of socket exists (e.g. /var/run)
    NSString *socketDir = [gSocketPath stringByDeletingLastPathComponent];
    [[NSFileManager defaultManager] createDirectoryAtPath:socketDir
                              withIntermediateDirectories:YES
                                               attributes:nil
                                                    error:nil];

    unlink(gSocketPath.UTF8String);

    gListenFd = socket(AF_UNIX, SOCK_STREAM, 0);
    if (gListenFd < 0) {
      perror("socket");
      return 1;
    }

    struct sockaddr_un addr;
    memset(&addr, 0, sizeof(addr));
    addr.sun_family = AF_UNIX;
    if (strlen(gSocketPath.UTF8String) >= sizeof(addr.sun_path)) {
      fprintf(stderr, "Socket path too long: %s\n", gSocketPath.UTF8String);
      return 1;
    }
    strncpy(addr.sun_path, gSocketPath.UTF8String, sizeof(addr.sun_path) - 1);

    if (bind(gListenFd, (struct sockaddr *)&addr, sizeof(addr)) != 0) {
      perror("bind");
      close(gListenFd);
      return 1;
    }

    // Allow non-root GUI process to connect to root LaunchDaemon socket.
    chmod(gSocketPath.UTF8String, 0666);

    if (listen(gListenFd, 16) != 0) {
      perror("listen");
      close(gListenFd);
      unlink(gSocketPath.UTF8String);
      return 1;
    }

    dispatch_source_t acceptSource =
        dispatch_source_create(DISPATCH_SOURCE_TYPE_READ, (uintptr_t)gListenFd, 0,
                               dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0));
    dispatch_source_set_event_handler(acceptSource, ^{
      struct sockaddr_un clientAddr;
      socklen_t clientLen = sizeof(clientAddr);
      int clientFd = accept(gListenFd, (struct sockaddr *)&clientAddr, &clientLen);
      if (clientFd < 0) return;

      int set = 1;
      setsockopt(clientFd, SOL_SOCKET, SO_NOSIGPIPE, &set, sizeof(set));
      struct timeval sndTimeout = {2, 0};
      setsockopt(clientFd, SOL_SOCKET, SO_SNDTIMEO, &sndTimeout, sizeof(sndTimeout));

      HelperClientConn *client = [[HelperClientConn alloc] initWithFd:clientFd];
      dispatch_sync(gStateQueue, ^{
        gClients[@(clientFd)] = client;
      });
      StartClientReader(client);
    });
    dispatch_resume(acceptSource);

    NSMutableArray<dispatch_source_t> *sigSources = [NSMutableArray array];
    for (NSNumber *sigNum in @[ @(SIGTERM), @(SIGINT) ]) {
      int sig = sigNum.intValue;
      signal(sig, SIG_IGN);
      dispatch_source_t sigSource =
          dispatch_source_create(DISPATCH_SOURCE_TYPE_SIGNAL, (uintptr_t)sig, 0,
                                 dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0));
      dispatch_source_set_event_handler(sigSource, ^{
        CleanupAndExit(0);
      });
      dispatch_resume(sigSource);
      [sigSources addObject:sigSource];
    }

    dispatch_main();
  }
  return 0;
}
