#include "smc.h"
#include <IOKit/IOKitLib.h>
#include <string.h>

#define KERNEL_INDEX_SMC 2
#define SMC_CMD_READ_BYTES 5
#define SMC_CMD_WRITE_BYTES 6
#define SMC_CMD_READ_INDEX 8
#define SMC_CMD_READ_KEYINFO 9

typedef struct { uint8_t major, minor, build, reserved; uint16_t release; } SMCVers;
typedef struct { uint16_t version, length; uint32_t cpuPLimit, gpuPLimit, memPLimit; } SMCPLimit;
typedef struct { uint32_t dataSize; uint32_t dataType; uint8_t dataAttributes; } SMCKeyInfo;

typedef struct {
    uint32_t key;
    SMCVers vers;
    SMCPLimit pLimitData;
    SMCKeyInfo keyInfo;
    uint8_t result, status, data8;
    uint32_t data32;
    uint8_t bytes[32];
} SMCKeyData;

static io_connect_t conn = 0;

static uint32_t fourcc(const char *s) {
    return ((uint32_t)s[0] << 24) | ((uint32_t)s[1] << 16) | ((uint32_t)s[2] << 8) | (uint32_t)s[3];
}

static void unfourcc(uint32_t v, char out[5]) {
    out[0] = (char)(v >> 24); out[1] = (char)(v >> 16); out[2] = (char)(v >> 8); out[3] = (char)v; out[4] = 0;
}

static kern_return_t call(SMCKeyData *in, SMCKeyData *out) {
    size_t outSize = sizeof(SMCKeyData);
    return IOConnectCallStructMethod(conn, KERNEL_INDEX_SMC, in, sizeof(SMCKeyData), out, &outSize);
}

int smc_open(void) {
    if (conn) return 0;
    io_service_t svc = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSMC"));
    if (!svc) return -1;
    kern_return_t kr = IOServiceOpen(svc, mach_task_self(), 0, &conn);
    IOObjectRelease(svc);
    return kr == KERN_SUCCESS ? 0 : (int)kr;
}

void smc_close(void) {
    if (conn) { IOServiceClose(conn); conn = 0; }
}

// Key info never changes, so caching it saves one kernel call per read.
#define INFO_CACHE_SIZE 128
static struct { uint32_t key; SMCKeyInfo info; } info_cache[INFO_CACHE_SIZE];
static int info_cache_len = 0;

static int key_info(uint32_t key, SMCKeyInfo *info) {
    for (int i = 0; i < info_cache_len; i++) {
        if (info_cache[i].key == key) { *info = info_cache[i].info; return 0; }
    }
    SMCKeyData in = {0}, out = {0};
    in.key = key;
    in.data8 = SMC_CMD_READ_KEYINFO;
    kern_return_t kr = call(&in, &out);
    if (kr != KERN_SUCCESS) return (int)kr;
    if (out.result != 0) return 1000 + out.result;
    *info = out.keyInfo;
    if (info_cache_len < INFO_CACHE_SIZE) {
        info_cache[info_cache_len].key = key;
        info_cache[info_cache_len].info = out.keyInfo;
        info_cache_len++;
    }
    return 0;
}

int smc_read(const char *key, char type[5], uint32_t *size, uint8_t bytes[32]) {
    if (smc_open() != 0) return -1;
    SMCKeyInfo info;
    int r = key_info(fourcc(key), &info);
    if (r) return r;
    SMCKeyData in = {0}, out = {0};
    in.key = fourcc(key);
    in.keyInfo.dataSize = info.dataSize;
    in.data8 = SMC_CMD_READ_BYTES;
    kern_return_t kr = call(&in, &out);
    if (kr != KERN_SUCCESS) return (int)kr;
    if (out.result != 0) return 1000 + out.result;
    unfourcc(info.dataType, type);
    *size = info.dataSize > 32 ? 32 : info.dataSize;
    memcpy(bytes, out.bytes, *size);
    return 0;
}

int smc_write(const char *key, const uint8_t *bytes, uint32_t size) {
    if (smc_open() != 0) return -1;
    SMCKeyInfo info;
    int r = key_info(fourcc(key), &info);
    if (r) return r;
    if (info.dataSize != size) return -2;
    SMCKeyData in = {0}, out = {0};
    in.key = fourcc(key);
    in.keyInfo.dataSize = size;
    in.data8 = SMC_CMD_WRITE_BYTES;
    memcpy(in.bytes, bytes, size);
    kern_return_t kr = call(&in, &out);
    if (kr != KERN_SUCCESS) return (int)kr;
    if (out.result != 0) return 1000 + out.result;
    return 0;
}

uint32_t smc_key_count(void) {
    char type[5]; uint32_t size; uint8_t b[32];
    if (smc_read("#KEY", type, &size, b) != 0) return 0;
    return ((uint32_t)b[0] << 24) | ((uint32_t)b[1] << 16) | ((uint32_t)b[2] << 8) | b[3];
}

int smc_key_at(uint32_t index, char key[5]) {
    if (smc_open() != 0) return -1;
    SMCKeyData in = {0}, out = {0};
    in.data8 = SMC_CMD_READ_INDEX;
    in.data32 = index;
    kern_return_t kr = call(&in, &out);
    if (kr != KERN_SUCCESS) return (int)kr;
    if (out.result != 0) return 1000 + out.result;
    unfourcc(out.key, key);
    return 0;
}
