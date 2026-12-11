# Network Architecture

## 1. Overview

This document describes the network architecture of the Enterprise Network Segmentation and Firewall Security Lab.

The environment is built using VMware Workstation and OPNsense. It implements four separate security zones connected through a centralized firewall.

The architecture follows a router-on-a-stick design, where a single OPNsense LAN parent interface carries untagged management traffic and tagged VLAN traffic.

## 2. Architecture Objectives

The network architecture is designed to:

- Separate devices according to their security roles.
- Provide centralized inter-VLAN routing.
- Enforce communication policies through OPNsense.
- Restrict access to network administration services.
- Provide controlled internet access.
- Simulate an enterprise network using virtual machines.

## 3. Physical and Logical Components

| Component | Configuration | Responsibility |
|---|---|---|
| VMware Workstation | Virtualization platform | Hosts the virtual infrastructure |
| VMnet8 | NAT network | Provides WAN connectivity |
| VMnet2 | Internal virtual network | Carries management and VLAN traffic |
| OPNsense | Version 26.7 | Router, firewall, DHCP, DNS and NAT |
| Ubuntu VM | 192.168.1.10 | Administrative workstation |
| Alpine VM 1 | VLAN 10 | Trusted client |
| Alpine VM 2 | VLAN 20 | IoT client |
| Alpine VM 3 | VLAN 30 | Guest client |

## 4. Network Topology

```mermaid
flowchart TB
    INTERNET((Internet))
    NAT["VMware VMnet8<br/>NAT Network"]
    FW["OPNsense 26.7<br/>Router and Firewall"]
    LAN["VMnet2<br/>Internal Network / Trunk"]

    INTERNET --- NAT
    NAT ---|"WAN interface"| FW
    FW ---|"LAN parent interface<br/>Untagged + VLAN 10, 20, 30"| LAN

    LAN --- ADMIN["Management<br/>Ubuntu<br/>192.168.1.10"]
    LAN --- TRUST["Trusted<br/>Alpine Linux<br/>VLAN 10"]
    LAN --- IOT["IoT<br/>Alpine Linux<br/>VLAN 20"]
    LAN --- GUEST["Guest<br/>Alpine Linux<br/>VLAN 30"]
```

## 5. Interface Design

OPNsense uses two primary virtual network connections.

| OPNsense interface | VMware network | Role |
|---|---|---|
| WAN | VMnet8 | External connectivity |
| LAN parent | VMnet2 | Internal network and VLAN trunk |

The LAN parent interface carries:

- Untagged traffic for Management.
- 802.1Q-tagged traffic for VLAN 10.
- 802.1Q-tagged traffic for VLAN 20.
- 802.1Q-tagged traffic for VLAN 30.

## 6. VLAN Design

| Network | VLAN ID | Subnet | Gateway | Security classification |
|---|---:|---|---|---|
| Management | Untagged | 192.168.1.0/24 | 192.168.1.1 | Administrative |
| Trusted | 10 | 192.168.10.0/24 | 192.168.10.1 | Trusted |
| IoT | 20 | 192.168.20.0/24 | 192.168.20.1 | Restricted |
| Guest | 30 | 192.168.30.0/24 | 192.168.30.1 | Untrusted |

Each VLAN has its own IP subnet and default gateway.

The OPNsense firewall routes traffic between these networks and applies the relevant interface rules.

## 7. IP Address Allocation

The following addresses were observed during the completed tests.

| Device | Network | IP address | Address assignment |
|---|---|---|---|
| OPNsense LAN | Management | 192.168.1.1 | Static |
| Ubuntu Admin | Management | 192.168.1.10 | Static |
| OPNsense VLAN 10 | Trusted | 192.168.10.1 | Static |
| Trusted Alpine | Trusted | 192.168.10.199 | DHCP |
| OPNsense VLAN 20 | IoT | 192.168.20.1 | Static |
| IoT Alpine | IoT | 192.168.20.143 | DHCP |
| OPNsense VLAN 30 | Guest | 192.168.30.1 | Static |
| Guest Alpine | Guest | 192.168.30.174 | DHCP |

The DHCP addresses are observed lease values and are not guaranteed to remain unchanged.

## 8. Client VLAN Interface Configuration

Each Alpine client uses an 802.1Q sub-interface corresponding to its assigned VLAN.

| Client | Parent interface | VLAN sub-interface |
|---|---|---|
| Trusted | eth0 | eth0.10 |
| IoT | eth0 | eth0.20 |
| Guest | eth0 | eth0.30 |

The parent interface is used for VLAN tagging and should not retain a competing IPv4 configuration when the client operates through its VLAN sub-interface.

## 9. Network Services Architecture

OPNsense provides centralized network services.

| Service | Provider | Purpose |
|---|---|---|
| DHCP | dnsmasq | Assigns client IP configuration |
| DNS | OPNsense resolver | Resolves domain names |
| NTP | OPNsense time service | Provides time synchronization |
| Routing | OPNsense | Routes traffic between VLANs |
| Firewall | OPNsense | Enforces network access policies |
| Outbound NAT | OPNsense | Translates internal traffic for WAN access |
| WAN NAT | VMware VMnet8 | Provides external network connectivity |

### DHCP

dnsmasq provides IP configuration to clients on the VLAN interfaces.

### DNS

Clients use their respective OPNsense gateway addresses for DNS resolution.

### NTP

IoT clients are permitted to use UDP port 123 for time synchronization.

### Outbound NAT

Internal IPv4 traffic is translated by OPNsense before leaving through the WAN interface. VMware NAT provides the external uplink.

## 10. Traffic Flow

### 10.1 Internal VLAN communication

When a client communicates with a device in another subnet:

1. The client identifies that the destination is outside its local subnet.
2. The client forwards the traffic to its default gateway.
3. OPNsense receives the traffic on the originating interface.
4. OPNsense evaluates the firewall rules.
5. If permitted, OPNsense routes the traffic to the destination network.
6. Stateful firewall tracking handles the return traffic.

### 10.2 Internet communication

Internet traffic follows this path:

```text
Client
  |
  v
VLAN Gateway
  |
  v
OPNsense Firewall Rules
  |
  v
Outbound NAT
  |
  v
WAN Interface
  |
  v
VMware VMnet8 NAT
  |
  v
Internet
```

Traffic is permitted or denied according to the policy assigned to its originating network.

### 10.3 Administrative communication

The administrative workstation uses:

```text
Ubuntu Admin VM
192.168.1.10
      |
      v
OPNsense Management LAN
192.168.1.1
      |
      v
HTTPS / TCP 443
```

The firewall management interface is restricted to the authorized administrative host.

## 11. Security Zone Communication Matrix

The following matrix summarizes the intended communication policy.

| Source | Management | Trusted | IoT | Guest | Internet |
|---|---|---|---|---|---|
| Management | Allowed services | Blocked | Blocked | Blocked | HTTP/HTTPS |
| Trusted | Restricted | Local subnet | SSH, ICMP | ICMP | Allowed |
| IoT | Blocked | Blocked | Local subnet | Blocked | HTTP/HTTPS |
| Guest | Blocked | Blocked | Blocked | Local subnet | HTTP/HTTPS, QUIC, ICMP |

This matrix describes routed network policy. It does not represent host-to-host restrictions within the same VLAN.

## 12. Firewall Enforcement Points

The firewall evaluates traffic on the interface where it enters.

| Interface | Primary enforcement responsibility |
|---|---|
| Management LAN | Restrict administration and private-network access |
| VLAN 10 | Allow controlled Trusted access and outbound connectivity |
| VLAN 20 | Restrict IoT communication to required services |
| VLAN 30 | Isolate Guest clients from internal networks |
| WAN | Handle external connectivity and stateful return traffic |

Firewall rules use aliases to simplify policy management.

The `ADMIN_HOSTS` alias identifies the authorized administrative workstation.

The `RFC1918` alias identifies private IPv4 network ranges.

The `WEB_PORTS` alias identifies TCP ports 80 and 443.

## 13. VMware Network Considerations

VMnet2 carries the untagged and tagged traffic between the virtual clients and OPNsense.

Unlike a managed physical switch, VMware VMnet2 does not enforce VLAN membership through access-port configurations.

Therefore:

- A virtual client can generate VLAN-tagged traffic itself.
- The client configuration determines which VLAN tag it sends.
- Firewall policies enforce routed access restrictions.
- The environment does not demonstrate physical switch port security.

This is an important distinction when interpreting the security boundaries of the lab.

## 14. Architecture Validation

The architecture was validated through the following tests:

- Client IP address and routing verification.
- Gateway reachability.
- DNS resolution.
- Internet connectivity.
- HTTP and HTTPS connectivity.
- Inter-VLAN access restrictions.
- Trusted-to-IoT SSH connectivity.
- OPNsense management access restrictions.
- Firewall Live View inspection.

The recorded tests confirmed the intended network segmentation and firewall policy behaviour.

## 15. Architecture Limitations

The current implementation has the following limitations:

- VMware VMnet2 does not enforce switch-level VLAN membership.
- VLAN hopping was not tested.
- Wireshark VLAN tag inspection was not completed.
- Same-VLAN host isolation is not provided by routed firewall rules.
- The architecture focuses on IPv4.
- Management authorization is based on source IP.
- Application-layer inspection is outside the current scope.
- DHCP lease persistence after Alpine reboot was not fully verified.

## 16. Conclusion

The architecture establishes a centralized, segmented virtual network with four distinct security zones.

OPNsense provides routing, network services, NAT, and stateful firewall enforcement. VMware Workstation provides the virtual infrastructure, while Ubuntu and Alpine Linux simulate administrative and endpoint devices.

