#ifndef THYRON_MOBILE_H
#define THYRON_MOBILE_H

#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

int32_t thyron_init(
    const char *control_url,
    const char *stun_server,
    const char *relay_server,
    const char *hostname
);
int32_t thyron_send_packet(
    const uint8_t *packet,
    uint32_t packet_len,
    uint8_t *out_buf,
    uint32_t out_buf_len
);
int32_t thyron_recv_packet(uint8_t *out_buf, uint32_t out_buf_len);
int32_t thyron_recv_packet_timeout(uint8_t *out_buf, uint32_t out_buf_len, uint32_t timeout_ms);
int32_t thyron_get_virtual_ip(char *out_buf, uint32_t out_len);
int32_t thyron_reconnect(void);
void thyron_shutdown(void);

#ifdef __cplusplus
}
#endif

#endif
