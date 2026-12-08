#!/bin/sh
sysctl -w net.ipv4.ip_forward=1
sysctl -w net.ipv4.tcp_l3mdev_accept=1
sysctl -w net.mpls.platform_labels=1048575
for d in /proc/sys/net/mpls/conf/*; do echo 1 > "$d/input"; done