#ifndef CSMC_H
#define CSMC_H

#include <stdint.h>
#include <stdbool.h>

int smc_open(void);
void smc_close(void);

int smc_read(const char *key, char type[5], uint32_t *size, uint8_t bytes[32]);

int smc_write(const char *key, const uint8_t *bytes, uint32_t size);

uint32_t smc_key_count(void);
int smc_key_at(uint32_t index, char key[5]);

#endif
