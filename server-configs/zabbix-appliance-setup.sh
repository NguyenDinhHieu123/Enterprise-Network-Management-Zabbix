#!/bin/bash
# ============================================================================
# Zabbix 7.0 LTS Appliance (Rocky Linux 8.10 - 192.168.99.10) Setup Summary
# Default Console Login: root / zabbix
# Default Web UI Login : Admin / zabbix (http://192.168.99.10)
# ============================================================================

# 1. Configure Static IP on eth0 (VLAN 99 Management)
cat << 'EOF' > /etc/sysconfig/network-scripts/ifcfg-eth0
DEVICE=eth0
BOOTPROTO=none
ONBOOT=yes
IPADDR=192.168.99.10
PREFIX=24
GATEWAY=192.168.99.254
DNS1=8.8.8.8
EOF

# 2. Restart Network & Verify Connectivity
systemctl restart network
ip a
ping -c 3 192.168.99.254
ping -c 3 192.168.99.20

# 3. Check Zabbix Server & Web Services / Logs
systemctl status zabbix-server nginx php-fpm --no-pager
tail -n 25 /var/log/zabbix/zabbix_server.log
