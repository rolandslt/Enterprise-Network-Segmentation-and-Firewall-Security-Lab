#!/bin/sh
# Guest VLAN 30 validation
# Run on the Guest Alpine client: 192.168.30.174/24
# Gateway: 192.168.30.1

PASS=0
FAIL=0

pass() {
    printf '[PASS] %s\n' "$1"
    PASS=$((PASS + 1))
}

fail() {
    printf '[FAIL] %s\n' "$1"
    FAIL=$((FAIL + 1))
}

printf '%s\n' "=== Guest VLAN 30 Tests ==="
printf 'Date: %s\n' "$(date 2>/dev/null || echo unavailable)"
printf 'Expected client: 192.168.30.174\n'
printf 'Expected gateway: 192.168.30.1\n'
printf '%s\n' "---------------------------"

# 1. Client address
if ip -4 addr show | grep -q '192\.168\.30\.174/'; then
    pass "Guest client has expected IP address"
else
    fail "Guest client does not show expected IP 192.168.30.174"
fi

# 2. Gateway reachability
if ping -c 2 -W 2 192.168.30.1 >/dev/null 2>&1; then
    pass "Guest gateway reachable"
else
    fail "Guest gateway not reachable"
fi

# 3. DNS resolution
if nslookup google.com >/dev/null 2>&1; then
    pass "DNS resolution works"
else
    fail "DNS resolution failed"
fi

# 4. Public ICMP should be allowed
if ping -c 2 -W 2 8.8.8.8 >/dev/null 2>&1; then
    pass "Public ICMP allowed"
else
    fail "Public ICMP failed (expected allowed)"
fi

# 5. OPNsense GUI access should be blocked
if nc -z -w 3 192.168.30.1 443 >/dev/null 2>&1; then
    fail "OPNsense GUI TCP/443 unexpectedly reachable"
else
    pass "OPNsense GUI TCP/443 blocked"
fi

# 6. Access to Trusted VLAN should be blocked
if ping -c 2 -W 2 192.168.10.199 >/dev/null 2>&1; then
    fail "Guest-to-Trusted ping unexpectedly allowed"
else
    pass "Guest-to-Trusted ping blocked"
fi

# 7. Access to IoT VLAN should be blocked
if ping -c 2 -W 2 192.168.20.143 >/dev/null 2>&1; then
    fail "Guest-to-IoT ping unexpectedly allowed"
else
    pass "Guest-to-IoT ping blocked"
fi

# 8. HTTP access should be allowed
if wget -q -T 10 -O /dev/null http://example.com; then
    pass "HTTP access works"
else
    fail "HTTP access failed"
fi

# 9. HTTPS access should be allowed
if wget -q -T 10 -O /dev/null https://example.com; then
    pass "HTTPS access works"
else
    fail "HTTPS access failed"
fi

printf '%s\n' "---------------------------"
printf 'Passed: %s\n' "$PASS"
printf 'Failed: %s\n' "$FAIL"
printf '%s\n' "Note: Correlate important blocked connections with OPNsense Live View."
[ "$FAIL" -eq 0 ]
