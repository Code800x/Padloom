// Native USB reader for a wired Flydigi Vader 4 in classic XInput mode.
#include <libusb-1.0/libusb.h>
#include <stdio.h>
#include <string.h>
#include <time.h>
#include <stdbool.h>

static long long milliseconds(void) {
    struct timespec t;
    clock_gettime(CLOCK_MONOTONIC, &t);
    return (long long)t.tv_sec * 1000 + t.tv_nsec / 1000000;
}

static int request(libusb_device_handle *h, unsigned char command, unsigned char arg) {
    unsigned char packet[15] = {0xa5, command, arg};
    packet[14] = packet[0] + command + arg;
    int n = 0;
    int rc = libusb_interrupt_transfer(h, 0x05, packet, sizeof packet, &n, 500);
    return rc ? rc : n == sizeof packet ? 0 : LIBUSB_ERROR_IO;
}

static int receive(libusb_device_handle *h, int command, unsigned char report[64], long long end) {
    while (milliseconds() < end) {
        int n = 0;
        int rc = libusb_interrupt_transfer(h, 0x81, report, 64, &n, 100);
        if (rc == LIBUSB_ERROR_TIMEOUT) continue;
        if (rc) return rc;
        if (n >= 27 && report[14] == 0xa5 && report[15] == command) return 0;
    }
    return LIBUSB_ERROR_TIMEOUT;
}

static int inspect(libusb_device_handle *h, bool profile) {
    unsigned char r[64];
    int rc = request(h, 0x10, 0);
    if (!rc) rc = receive(h, 0x10, r, milliseconds()+2000);
    if (rc) return rc;
    printf("Modelo %u, firmware %u.%u.%u.%u\n", r[16], r[22]>>4, r[22]&15, r[21]>>4, r[21]&15);
    if (!profile) return 0;
    if (r[16] != 85 && r[16] != 91 && r[16] != 105) return LIBUSB_ERROR_NOT_SUPPORTED;
    rc = request(h, 0x20, 0);
    if (!rc) rc = receive(h, 0x20, r, milliseconds()+2000);
    if (rc) return rc;
    unsigned slot = r[16];
    if (slot > 3) return LIBUSB_ERROR_IO;
    printf("Slot informado: %u\n", slot+1);
    rc = request(h, 0x21, slot);
    if (rc) return rc;
    unsigned char parts[256][10];
    bool seen[256] = {false};
    unsigned count = 0;
    long long end = milliseconds()+2500;
    while ((rc = receive(h, 0x22, r, end)) == 0) {
        unsigned i = r[16];
        if (seen[i] && memcmp(parts[i], r+17, 10)) return LIBUSB_ERROR_IO;
        if (!seen[i]) { seen[i] = true; count++; memcpy(parts[i], r+17, 10); }
    }
    if (rc != LIBUSB_ERROR_TIMEOUT || !count) return rc;
    printf("Fragmentos distintos recebidos: %u\n",count);
    for (unsigned i=0; i<256; ++i) if (seen[i]) {
        printf("%03u ",i);
        for (unsigned j=0; j<10; ++j) printf("%02x", parts[i][j]);
        puts("");
    }
    return 0;
}

int main(int argc, char **argv) {
    bool profile = argc == 2 && !strcmp(argv[1],"perfil");
    if (argc != 1 && !profile) { fprintf(stderr,"Uso: vader4 [perfil]\n"); return 2; }
    libusb_context *ctx;
    if (libusb_init(&ctx)) return 1;
    libusb_device **devices = NULL;
    ssize_t n = libusb_get_device_list(ctx,&devices);
    int rc = n < 0 ? (int)n : LIBUSB_ERROR_NO_DEVICE;
    for (ssize_t i=0; i<n; ++i) {
        struct libusb_device_descriptor d;
        if (libusb_get_device_descriptor(devices[i],&d) || d.idVendor!=0x045e || d.idProduct!=0x028e) continue;
        libusb_device_handle *h = NULL;
        rc = libusb_open(devices[i],&h);
        if (rc) continue;
        unsigned char product[64];
        int len = libusb_get_string_descriptor_ascii(h,d.iProduct,product,sizeof product);
        if (len!=14 || memcmp(product,"Flydigi VADER4",14)) { libusb_close(h); rc=LIBUSB_ERROR_NO_DEVICE; continue; }
        rc = libusb_set_auto_detach_kernel_driver(h,1);
        if (!rc) rc = libusb_claim_interface(h,0);
        if (!rc) {
            rc = inspect(h,profile);
            int release = libusb_release_interface(h,0);
            if (!rc) rc=release;
        }
        libusb_close(h);
        break;
    }
    if (devices) libusb_free_device_list(devices,1);
    libusb_exit(ctx);
    if (rc) fprintf(stderr,"Consulta USB: %s\n",libusb_error_name(rc));
    return rc ? 1 : 0;
}
