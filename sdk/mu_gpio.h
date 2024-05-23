//
// mu_gpio.h: Driver for MU GPIO IP
//
// Copyright 2024 Wenting Zhang <zephray@outlook.com>
//
// Permission is hereby granted, free of charge, to any person obtaining a copy
// of this software and associated documentation files (the "Software"), to deal
// in the Software without restriction, including without limitation the rights
// to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
// copies of the Software, and to permit persons to whom the Software is
// furnished to do so, subject to the following conditions:
//
// The above copyright notice and this permission notice shall be included in
// all copies or substantial portions of the Software.
//
// THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
// IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
// FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
// AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
// LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
// OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
// SOFTWARE.
//
#pragma once

#include "mu_sdk.h"

// Hardware Registers
typedef struct {
    volatile uint32_t REG_ODR;
    volatile uint32_t REG_IDR;
    volatile uint32_t REG_BSR;
    volatile uint32_t REG_BCR;
    volatile uint32_t REG_OER;
} mu_gpio_inst_t;

// Driver Context
typedef struct {
    mu_gpio_inst_t *inst;
    uint32_t odmask;
} mu_gpio_t;

// Parameters
typedef enum {
    GPIO_IN,
    GPIO_OUT,
    GPIO_OD // Emulated open-drain inout
} mu_gpio_dir_t;

// Functions
void mu_gpio_init(mu_gpio_t *ctx, mu_gpio_inst_t *inst);
void mu_gpio_set_dir(mu_gpio_t *ctx, int pin, mu_gpio_dir_t dir);
void mu_gpio_put(mu_gpio_t *ctx, int pin, int val);
int mu_gpio_get(mu_gpio_t *ctx, int pin);
