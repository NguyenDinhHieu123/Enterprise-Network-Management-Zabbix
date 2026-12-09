# Enterprise Network Infrastructure & Zabbix Monitoring System

A multi-layer enterprise network simulation built in **GNS3** and integrated with **Zabbix 7.0 LTS** and **Ubuntu Server 26.04** for centralized monitoring, internal enterprise services, and automated Cisco configuration backup/restoration.

---

## 1. Network Topology

![GNS3 Network Topology](./Images/Sơ%20đồ%20GNS3.png)

### Architecture Overview
- **Edge Layer (`Edge1`, `Edge2`)**: Dual Internet edge routers running **NAT Overload**, **OSPF Area 0** (`default-information originate`), and **GRE over IPSec VPN** connectivity to the Branch office.
- **Core / Distribution Layer (`DS1`, `DS2`)**: Layer 3 switches handling **Inter-VLAN Routing**, **HSRP** gateway redundancy, **DHCP Server**, **OSPF**, **Rapid PVST+ (RSTP)**, and **Extended ACLs** for Guest VLAN isolation.
- **Access Layer (`ASW1`, `ASW2`, `ASW3`)**: Access switches enforcing Layer 2 security (**Port Security**, **DHCP Snooping**, **BPDU Guard / PortFast**, **DAI**), **802.1Q Trunking**, and out-of-band management via **VLAN 99**.
- **Branch Office (`BRANCH`, `SW-BR`, `PC4`)**: Remote branch LAN (`192.168.40.0/24`) connected via Serial link (`Edge2 s2/0` ↔ `BRANCH s2/0`) with **GRE over IPSec VPN**.
- **Management & Server Farm (`VLAN 99`)**: Bridged from `DS1 (e1/2)` through GNS3 Cloud (`VMnet2`) to **Zabbix 7.0 Appliance** (`192.168.99.10`) and **Ubuntu Server** (`192.168.99.20`).

---

## 2. IP & VLAN Addressing Plan

| VLAN / Link | Description | Subnet | Gateway / HSRP VIP |
| :--- | :--- | :--- | :--- |
| **VLAN 10** | Financial Department | `192.168.10.0/24` | `192.168.10.254` (`DS1` Active) |
| **VLAN 20** | IT Department | `192.168.20.0/24` | `192.168.20.254` (`DS2` Active) |
| **VLAN 30** | Guest Network (Isolated via ACL) | `192.168.30.0/24` | `192.168.30.254` (`DS1` Active) |
| **VLAN 99** | Management & Servers | `192.168.99.0/24` | `192.168.99.254` (`DS1` Active) |
| `Edge1 e0/1 ↔ DS1 e0/1` | Point-to-Point Link | `10.0.1.0/30` | `10.0.1.1` ↔ `10.0.1.2` |
| `Edge2 e0/1 ↔ DS2 e0/1` | Point-to-Point Link | `10.0.2.0/30` | `10.0.2.1` ↔ `10.0.2.2` |
| `DS1 e0/2 ↔ DS2 e0/2` | Distribution Interlink | `10.0.34.0/30` | `10.0.34.1` ↔ `10.0.34.2` |
| `Edge1 e0/2 ↔ Edge2 e0/2` | Edge Interlink | `10.0.12.0/30` | `10.0.12.1` ↔ `10.0.12.2` |
| `Edge2 s2/0 ↔ BRANCH s2/0` | WAN Serial Link | `10.0.23.0/30` | `10.0.23.1` ↔ `10.0.23.2` |

### Management & Server Hosts (`VLAN 99`)
- `192.168.99.1` / `.2`: `DS1` / `DS2`
- `192.168.99.10`: **Zabbix 7.0 LTS Server** (Rocky Linux 8.10 Appliance)
- `192.168.99.11` – `.13`: `ASW1`, `ASW2`, `ASW3`
- `192.168.99.20`: **Ubuntu Server 26.04** (DNS, Web, Mail, TFTP Backup, Zabbix Agent)

---

## 3. Repository Structure

```text
Enterprise-Network-Management-Zabbix/
├── README.md
├── .gitignore
├── configs-devices/              # Live TFTP backups (*-backup.cfg) from GNS3 devices
│   └── cli-setup/                # Clean, commented Cisco CLI configuration scripts
├── server-configs/               # Extracted Ubuntu Server service configurations
│   ├── bind9/                    # Internal DNS zone (enterprise.local) & forwarders
│   ├── mail/                     # Postfix SMTP configuration
│   ├── netplan/                  # Static IP configuration (192.168.99.20/24)
│   ├── nginx/                    # Web server configuration & portal page
│   ├── tftp/                     # tftpd-hpa configuration (--secure --create)
│   └── zabbix-agent/             # Zabbix Agent configuration
└── Images/                       # Topology & Zabbix monitoring/testing screenshots
```

---

## 4. Enterprise Services (Ubuntu Server - `192.168.99.20`)

- **DNS (`BIND9`)**: Authoritative zone for `enterprise.local` (`web.enterprise.local`, `mail.enterprise.local`, `zabbix.enterprise.local`) with DNS forwarding (`8.8.8.8`, `1.1.1.1`) for Internet resolution.
- **Web (`Nginx`)**: Internal portal hosted at `http://192.168.99.20` (`http://web.enterprise.local`).
- **Backup & Restore (`tftpd-hpa`)**: Centralized TFTP repository (`/srv/tftp`) for backing up and restoring Cisco device configurations:
  ```cisco
  ! Backup running-config to TFTP server
  DS1# copy running-config tftp://192.168.99.20/DS1-backup.cfg

  ! Restore startup-config from TFTP server
  ASW3# copy tftp://192.168.99.20/ASW3-backup.cfg startup-config
  ASW3# reload
  ```
- **Host Monitoring (`Zabbix Agent`)**: Reports CPU, memory, disk, and service health of Ubuntu Server to Zabbix (`192.168.99.10:10050`).

---

## 5. Zabbix Monitoring & Fault Testing

### Monitored Devices & Dashboard
All Cisco devices are monitored via **SNMPv2c** (`Cisco IOS by SNMP` template, community `zabbix_ro`) and **ICMP Ping**.

![Monitored Devices](./Images/Các%20thiết%20bị%20trong%20sơ%20đồ%20mạng%20được%20quản%20lí%20.png)

![Zabbix Dashboard](./Images/Zabbix%20DashBoard.png)

### Fault Detection Verification
1. **Device Down (`ASW3` / `ASW1` stopped or unreachable)**: Zabbix triggers a **High** severity alert (`Unavailable by ICMP ping`).
2. **Device Restarted**: Upon recovery, Zabbix detects uptime reset (`has been restarted (uptime < 10m)`).

![Zabbix Alert on Switch Down](./Images/Zabbix%20báo%20lỗi%20khi%20ASW1%20shut.png)

![ASW1 Normal Operation](./Images/ASW1%20khi%20đang%20hoạt%20động%20bình%20thường.png)

---

## 6. How to Run This Lab

1. Download the `.gns3project` archive (available under **Releases** if attached) and open it in **GNS3**.
2. Import **Zabbix 7.0 LTS Appliance (`.ovf`)** into VMware Workstation, attach its NIC to **`VMnet2`**, and configure static IP `192.168.99.10/24` (Gateway `192.168.99.254`).
3. Attach **Ubuntu Server** NIC to **`VMnet2`** with static IP `192.168.99.20/24` (Gateway `192.168.99.254`).
4. Ensure **GNS3 VM** has `eth2` bridged to **`VMnet2`** (`sudo ip link set eth2 up`).
5. Access Zabbix Web UI at `http://192.168.99.10` (`Admin` / `zabbix`) and Web Portal at `http://192.168.99.20`.
