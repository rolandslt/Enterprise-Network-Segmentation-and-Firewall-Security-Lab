# Enterprise Network Segmentation and Firewall Security Lab

**A Virtualized Network Security Project Using VMware Workstation, OPNsense, Ubuntu, and Alpine Linux**

## 1. Project Overview

This project demonstrates the design, implementation, and security validation of a segmented enterprise-style network using virtualization technologies.

The environment uses OPNsense as a central router and firewall to separate network resources into four security zones:

- Management
- Trusted
- IoT
- Guest

Each zone has its own IPv4 subnet and firewall policy. Network communication is controlled according to least-privilege principles, allowing only the services and connections required by each zone.

The project focuses on practical network security engineering, including VLAN configuration, inter-VLAN routing, firewall policy enforcement, network isolation, DHCP, DNS, and connectivity validation.


![OPNsense Dashboard](evidence/management/screenshots/Dashboard.png)

## 2. Project Objectives

The main objectives are to:

- Design a segmented network architecture using separate security zones.
- Implement IEEE 802.1Q VLAN tagging.
- Configure router-on-a-stick inter-VLAN routing.
- Deploy OPNsense as a stateful firewall.
- Implement least-privilege firewall policies.
- Restrict administrative access to a dedicated management workstation.
- Isolate IoT and Guest networks from private internal networks.
- Configure DHCP, DNS, NTP, and outbound NAT.
- Validate allowed and denied network traffic.
- Investigate firewall decisions using OPNsense Live View.

## 3. Technologies and Tools

| Technology | Purpose |
|---|---|
| VMware Workstation | Virtual infrastructure |
| OPNsense 26.7 | Routing, firewall, NAT, and network services |
| Ubuntu Linux | Administrative workstation |
| Alpine Linux | Simulated network clients |
| IEEE 802.1Q | VLAN tagging |
| dnsmasq | DHCP services |
| OPNsense DNS resolver | DNS resolution |
| Linux networking utilities | Connectivity and service testing |

## 4. Network Architecture

The network uses a centralized firewall architecture.

OPNsense connects to the external network through VMware NAT and provides internal connectivity through a trunk interface.

<AsyncImage query="professional network security architecture diagram firewall router VLAN segmentation management trusted IoT guest network topology" aspectRatio="16:9" width="100%" />

### Logical topology

```mermaid
flowchart TB
    INTERNET((Internet))
    NAT["VMware VMnet8<br/>NAT Network"]
    FW["OPNsense 26.7<br/>Router and Firewall"]
    SW["VMware VMnet2<br/>Internal VLAN Network"]

    INTERNET --- NAT
    NAT ---|WAN| FW
    FW ---|"LAN parent: untagged + VLAN tags"| SW

    SW --- ADMIN["Management Workstation<br/>Ubuntu<br/>192.168.1.10"]
    SW --- TRUST["Trusted Client<br/>VLAN 10<br/>192.168.10.199"]
    SW --- IOT["IoT Client<br/>VLAN 20<br/>192.168.20.143"]
    SW --- GUEST["Guest Client<br/>VLAN 30<br/>192.168.30.174"]
```

The internal network uses one untagged management segment and three tagged VLANs.

## 5. Network Segmentation and Addressing

All internal networks use independent `/24` IPv4 subnets.

| Security zone | VLAN ID | Network | Gateway | Tested client address |
|---|---:|---|---|---|
| Management | Untagged | 192.168.1.0/24 | 192.168.1.1 | 192.168.1.10 |
| Trusted | 10 | 192.168.10.0/24 | 192.168.10.1 | 192.168.10.199 |
| IoT | 20 | 192.168.20.0/24 | 192.168.20.1 | 192.168.20.143 |
| Guest | 30 | 192.168.30.0/24 | 192.168.30.1 | 192.168.30.174 |
| WAN | — | VMware VMnet8 NAT | VMware | DHCP |

The listed client addresses are observed DHCP addresses, not guaranteed permanent reservations.

### Security zone responsibilities

**Management**

Dedicated to administering OPNsense. Only the authorized Ubuntu workstation should access the firewall management interface.

**Trusted**

Represents trusted user devices. It has general outbound connectivity and explicitly permitted access to selected services on IoT and Guest networks.

**IoT**

Represents lower-trust connected devices. It is restricted to DNS, NTP, gateway diagnostics, and HTTP/HTTPS connectivity.

**Guest**

Represents visitor devices. It has limited internet access and cannot initiate connections to private internal networks.

## 6. VLAN Configuration

OPNsense uses a parent LAN interface for the VLAN trunk.

| Interface | VLAN ID | Network |
|---|---:|---|
| LAN parent | Untagged | Management |
| VLAN 10 | 10 | Trusted |
| VLAN 20 | 20 | IoT |
| VLAN 30 | 30 | Guest |

The Alpine clients use corresponding VLAN sub-interfaces:

- Trusted: `eth0.10`
- IoT: `eth0.20`
- Guest: `eth0.30`

The VMware internal network carries the tagged traffic between the firewall and virtual clients.

**Important implementation detail:** The parent client interface must not retain an active IP configuration when the client is intended to communicate through its VLAN sub-interface.

## 7. Network Services

| Service | Configuration | Purpose |
|---|---|---|
| DHCP | dnsmasq | Automatic client addressing |
| DNS | OPNsense resolver | Centralized DNS resolution |
| NTP | OPNsense time service | Time synchronization for IoT |
| Routing | OPNsense | Inter-VLAN routing |
| NAT | OPNsense outbound NAT | Internet connectivity |
| WAN | VMware VMnet8 NAT | External network access |
| Administration | HTTPS, TCP 443 | Restricted firewall management |

The implementation uses dnsmasq for DHCP.

## 8. Firewall Architecture and Security Policy

The firewall follows a stateful, interface-based policy model.

Rules are evaluated from top to bottom on the interface where traffic enters. Specific exceptions are placed above blocking rules.

### 8.1 Firewall aliases

| Alias | Value | Purpose |
|---|---|---|
| ADMIN_HOSTS | 192.168.1.10 | Authorized administrator |
| RFC1918 | 10.0.0.0/8, 172.16.0.0/12, 192.168.0.0/16 | Private address ranges |
| WEB_PORTS | TCP 80, 443 | HTTP and HTTPS |

### 8.2 Management LAN policy

The management network permits administrative HTTPS, DNS, and gateway diagnostics. Access to private networks is restricted.

| # | Action | Protocol | Source | Destination | Port |
|---:|---|---|---|---|---|
| 1 | Pass | TCP | ADMIN_HOSTS | This Firewall | 443 |
| 2 | Pass | TCP/UDP | LAN net | LAN address | 53 |
| 3 | Pass | ICMP echo | ADMIN_HOSTS | LAN address | — |
| 4 | Block | Any | LAN net | This Firewall | Any |
| 5 | Block | Any | LAN net | RFC1918 | Any |
| 6 | Pass | TCP | ADMIN_HOSTS | Any | WEB_PORTS |

The original broad default IPv4 and IPv6 LAN allow rules are disabled.

### 8.3 Trusted VLAN policy

Trusted clients can initiate SSH connections to IoT and ICMP requests to IoT and Guest. General outbound connectivity is allowed after private-network restrictions are evaluated.

| # | Action | Protocol | Source | Destination | Port |
|---:|---|---|---|---|---|
| 1 | Pass | TCP/UDP | Trusted net | Trusted address | 53 |
| 2 | Pass | ICMP echo | Trusted net | Trusted address | — |
| 3 | Block | Any | Trusted net | This Firewall | Any |
| 4 | Pass | TCP | Trusted net | IoT net | 22 |
| 5 | Pass | ICMP echo | Trusted net | IoT net | — |
| 6 | Pass | ICMP echo | Trusted net | Guest net | — |
| 7 | Block | Any | Trusted net | RFC1918 | Any |
| 8 | Pass | Any | Trusted net | Any | Any |

### 8.4 IoT VLAN policy

IoT devices receive restricted access to network services and the internet.

| # | Action | Protocol | Source | Destination | Port |
|---:|---|---|---|---|---|
| 1 | Pass | TCP/UDP | IoT net | IoT address | 53 |
| 2 | Pass | UDP | IoT net | IoT address | 67 |
| 3 | Pass | UDP | IoT net | IoT address | 123 |
| 4 | Pass | ICMP echo | IoT net | IoT address | — |
| 5 | Block | Any | IoT net | This Firewall | Any |
| 6 | Block | Any | IoT net | RFC1918 | Any |
| 7 | Pass | TCP | IoT net | Any | WEB_PORTS |

Outbound ICMP to public destinations is not permitted.

### 8.5 Guest VLAN policy

Guest devices are restricted to DNS, DHCP, gateway diagnostics, web access, QUIC, and public ICMP.

| # | Action | Protocol | Source | Destination | Port |
|---:|---|---|---|---|---|
| 1 | Pass | TCP/UDP | Guest net | Guest address | 53 |
| 2 | Pass | UDP | Guest net | Guest address | 67 |
| 3 | Pass | ICMP echo | Guest net | Guest address | — |
| 4 | Block | Any | Guest net | This Firewall | Any |
| 5 | Block | Any | Guest net | RFC1918 | Any |
| 6 | Pass | TCP | Guest net | Any | WEB_PORTS |
| 7 | Pass | UDP | Guest net | Any | 443 |
| 8 | Pass | ICMP echo | Guest net | Any | — |

The private-network block is evaluated before the outbound public ICMP permission.

## 9. Security Validation and Testing

Testing was conducted from the Ubuntu management workstation and the three Alpine clients.

### 9.1 Connectivity tests

| Test | Command |
|---|---|
| IP configuration | `ip -4 addr` |
| Routing table | `ip route` |
| Gateway connectivity | `ping -c 4 GATEWAY_IP` |
| DNS resolution | `nslookup google.com` |
| Public connectivity | `ping -c 4 8.8.8.8` |
| HTTPS connectivity | `wget -T 10 -O /dev/null https://example.com` |
| HTTP connectivity | `curl -I -4 --max-time 10 http://example.com` |
| SSH service | `nc -z -v TARGET_IP 22` |

Firewall Live View was used to inspect pass and block decisions.

### 9.2 Verified results

| Security test | Expected result | Observed result |
|---|---|---|
| Admin → OPNsense GUI | Allow | PASS |
| Admin → OPNsense gateway ping | Allow | PASS |
| Admin → DNS | Allow | PASS |
| Admin → HTTP | Allow | PASS |
| Admin → HTTPS | Allow | PASS |
| Admin → Trusted | Block | BLOCKED |
| Admin → IoT | Block | BLOCKED |
| Admin → Guest | Block | BLOCKED |
| Trusted → OPNsense GUI | Block | BLOCKED |
| IoT → OPNsense GUI | Block | BLOCKED |
| Guest → OPNsense GUI | Block | BLOCKED |
| Trusted → IoT ping | Allow | PASS |
| Trusted → Guest ping | Allow | PASS |
| Trusted → IoT SSH | Allow | PASS |
| Trusted → public internet | Allow | PASS |
| IoT → public ping | Block | BLOCKED |
| IoT → HTTP/HTTPS | Allow | PASS |
| IoT → DNS | Allow | PASS |
| IoT → NTP | Allow | PASS |
| Guest → public ping | Allow | PASS |
| Guest → HTTPS | Allow | PASS |
| Guest → DNS | Allow | PASS |
| Guest → Trusted | Block | BLOCKED |
| Guest → IoT | Block | BLOCKED |
| IoT → Trusted | Block | BLOCKED |
| IoT → Guest | Block | BLOCKED |

The results are based on the recorded tests. They do not represent a full penetration test or exhaustive validation of every port and protocol.

## 10. Security Outcomes

The implemented policy establishes the following security boundaries:

| Network | Permitted access | Restricted access |
|---|---|---|
| Management | OPNsense administration, DNS, gateway ping, public HTTP/HTTPS | Other private networks |
| Trusted | General outbound access, selected IoT SSH and ICMP, Guest ICMP | Firewall management and other private destinations |
| IoT | DNS, NTP, gateway ping, HTTP/HTTPS | Firewall management, other private networks, outbound ICMP |
| Guest | DNS, DHCP, gateway ping, HTTP/HTTPS, QUIC, public ICMP | Firewall management and private networks |

These controls demonstrate network-level separation and service-based access restrictions.

## 11. Known Limitations

The following limitations define the current scope of the project:

- VMware VMnet2 does not enforce VLAN membership like a managed physical switch.
- VLAN hopping and unauthorized VLAN-tagging attacks were not tested.
- Wireshark packet-level inspection of VLAN tags was not completed.
- Routed firewall rules do not isolate devices communicating within the same VLAN.
- Management restrictions depend on the administrator's source IP address.
- The project focuses on IPv4.
- HTTP/HTTPS filtering is based on ports, not application-layer inspection.
- DHCP automatic persistence after Alpine reboot was not fully verified.
- The virtual environment does not reproduce all physical switch security features.

## 12. Conclusion

This project successfully demonstrates the implementation of a segmented virtual network using OPNsense and VMware Workstation.

Four security zones were established with independent IP networks and dedicated firewall policies.

The testing confirmed that:
- Administrative access is restricted to the designated management workstation.
- Trusted clients have only the explicitly permitted access to IoT and Guest.
- IoT and Guest are isolated from other private networks.
- Internet and DNS access follow the intended policies.
- OPNsense enforces the configured network security boundaries.

**Project status: Core network implementation, firewall hardening, and functional policy validation completed.**