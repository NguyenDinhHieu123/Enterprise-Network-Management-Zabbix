#!/bin/bash
# ============================================================================
# Ubuntu Server 26.04 LTS (192.168.99.20) - Full Setup Commands Summary
# Services: Netplan, Web (Nginx), DNS (BIND9), Mail (Postfix/Dovecot),
#           Backup (TFTP), Zabbix Agent
# ============================================================================

# ----------------------------------------------------------------------------
# 1. Static IP Configuration via Netplan (VLAN 99 Management)
# ----------------------------------------------------------------------------
sudo tee /etc/netplan/00-installer-config.yaml > /dev/null << 'EOF'
network:
  version: 2
  ethernets:
    ens33:
      addresses:
        - 192.168.99.20/24
      routes:
        - to: default
          via: 192.168.99.254
      nameservers:
        addresses: [8.8.8.8, 1.1.1.1]
EOF

sudo chmod 600 /etc/netplan/00-installer-config.yaml
sudo netplan apply

# ----------------------------------------------------------------------------
# 2. Fix APT Mirror & Install All Enterprise Services
# ----------------------------------------------------------------------------
sudo sed -i -E 's|https?://fpt\.vn[^ ]*|http://archive.ubuntu.com/ubuntu|g' /etc/apt/sources.list /etc/apt/sources.list.d/*.list /etc/apt/sources.list.d/*.sources 2>/dev/null

# (Optional: if using temporary NAT adapter ens34 for fast package download)
# sudo netplan set ethernets.ens34.dhcp4=true && sudo netplan apply
# sudo ip route del default via 192.168.99.254

sudo apt update
sudo apt install -y bind9 nginx postfix dovecot-imapd dovecot-pop3d tftpd-hpa zabbix-agent

# ----------------------------------------------------------------------------
# 3. Web Server (Nginx)
# ----------------------------------------------------------------------------
sudo tee /var/www/html/index.html > /dev/null << 'EOF'
<!DOCTYPE html>
<html>
<head><meta charset="utf-8"><title>Enterprise Portal</title></head>
<body style="font-family: Arial; text-align: center; margin-top: 50px;">
  <h1>Hệ thống Mạng Doanh Nghiệp (Enterprise Network)</h1>
  <p>Web Server: <b>web.enterprise.local</b> (192.168.99.20)</p>
  <p>Zabbix Management: <a href="http://192.168.99.10">http://zabbix.enterprise.local (192.168.99.10)</a></p>
</body>
</html>
EOF

sudo systemctl restart nginx

# ----------------------------------------------------------------------------
# 4. DNS Server (BIND9 - enterprise.local + Internet Forwarders)
# ----------------------------------------------------------------------------
sudo tee /etc/bind/named.conf.local > /dev/null << 'EOF'
zone "enterprise.local" {
    type master;
    file "/etc/bind/db.enterprise.local";
};
EOF

sudo tee /etc/bind/db.enterprise.local > /dev/null << 'EOF'
$TTL    604800
@       IN      SOA     ns1.enterprise.local. admin.enterprise.local. (
                              2         ; Serial
                         604800         ; Refresh
                          86400         ; Retry
                        2419200         ; Expire
                         604800 )       ; Negative Cache TTL
;
@       IN      NS      ns1.enterprise.local.
@       IN      MX 10   mail.enterprise.local.
ns1     IN      A       192.168.99.20
web     IN      A       192.168.99.20
mail    IN      A       192.168.99.20
zabbix  IN      A       192.168.99.10
EOF

sudo tee /etc/bind/named.conf.options > /dev/null << 'EOF'
options {
    directory "/var/cache/bind";
    forwarders { 8.8.8.8; 1.1.1.1; };
    allow-query { any; };
    recursion yes;
    dnssec-validation auto;
    listen-on-v6 { any; };
};
EOF

sudo named-checkconf
sudo systemctl restart bind9

# ----------------------------------------------------------------------------
# 5. Backup Server (TFTP - tftpd-hpa)
# ----------------------------------------------------------------------------
sudo mkdir -p /srv/tftp
sudo chown -R tftp:tftp /srv/tftp
sudo chmod 777 /srv/tftp

sudo tee /etc/default/tftpd-hpa > /dev/null << 'EOF'
TFTP_USERNAME="tftp"
TFTP_DIRECTORY="/srv/tftp"
TFTP_ADDRESS=":69"
TFTP_OPTIONS="--secure --create"
EOF

sudo systemctl restart tftpd-hpa

# ----------------------------------------------------------------------------
# 6. Mail Server (Postfix + Dovecot)
# ----------------------------------------------------------------------------
sudo postconf -e "home_mailbox = Maildir/"
sudo postconf -e "mynetworks = 127.0.0.0/8 192.168.0.0/16"
sudo systemctl restart postfix dovecot

# ----------------------------------------------------------------------------
# 7. Zabbix Agent (Monitored by Zabbix Server 192.168.99.10)
# ----------------------------------------------------------------------------
sudo sed -i 's/^Server=127.0.0.1/Server=192.168.99.10/' /etc/zabbix/zabbix_agentd.conf
sudo sed -i 's/^ServerActive=127.0.0.1/ServerActive=192.168.99.10/' /etc/zabbix/zabbix_agentd.conf
sudo sed -i 's/^Hostname=Zabbix server/Hostname=Ubuntu-Server/' /etc/zabbix/zabbix_agentd.conf
sudo systemctl restart zabbix-agent

# ----------------------------------------------------------------------------
# 8. Verification Commands
# ----------------------------------------------------------------------------
# nslookup web.enterprise.local 192.168.99.20
# ls -lh /srv/tftp/
# echo "Test mail" | sendmail administrator@enterprise.local
# sudo systemctl status nginx bind9 tftpd-hpa postfix dovecot zabbix-agent --no-pager
