MUSDK_PATH ?= ${shell pwd}
CSRC += \
	$(MUSDK_PATH)/mu_gpio.c
CFLAGS += -I$(MUSDK_PATH)