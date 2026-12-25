# The services of a device, their processes, and the difference between two devices.
all:

device.map:
	./collect.sh > $@

check:
	@bash test.sh

clean:
	rm -f device.map

.PHONY: all check clean
