#!/bin/sh
set -eu
cd "$(dirname "$0")"
xml=/usr/share/wayland-protocols/staging/ext-idle-notify/ext-idle-notify-v1.xml
wayland-scanner client-header "$xml" protocol.h
wayland-scanner private-code "$xml" protocol.c
cc -Wall -O2 idle.c protocol.c -lwayland-client -o idle.new
mv idle.new idle
