
#!/bin/sh

# ============================================================
# Enterprise Network Segmentation and Firewall Security Lab
# Management LAN Security Tests
#
# Machine: Ubuntu Admin VM
# IP:      192.168.1.10
# Gateway: 192.168.1.1
# ============================================================

# -------------------- Configuration -------------------------

GATEWAY="192.168.1.1"
FIREWALL_IP="192.168.1.1"

TRUSTED_IP="192.168.10.199"
IOT_IP="192.168.20.143"
GUEST_IP="192.168.30.174"

DNS_TEST_DOMAIN="google.com"
PUBLIC_IP="8.8.8.8"

PASS_COUNT=0
FAIL_COUNT=0
SKIP_COUNT=0

# -------------------- Result Functions -----------------------

pass() {
    echo "[PASS] $1"
    PASS_COUNT=$((PASS_COUNT + 1))
}

fail() {
    echo "[FAIL] $1"
    FAIL_COUNT=$((FAIL_COUNT + 1))
}

skip() {
    echo "[SKIP] $1"
    SKIP_COUNT=$((SKIP_COUNT + 1))
}

# -------------------- Test Functions -------------------------

check_ping() {
    ping -c 1 -W 2 "$1" >/dev/null 2>&1
}

check_tcp() {
    if ! command -v nc >/dev/null 2>&1; then
        return 2
    fi

    nc -z -w 3 "$1" "$2" >/dev/null 2>&1
}

check_dns() {
    nslookup "$DNS_TEST_DOMAIN" >/dev/null 2>&1
}

check_http() {
    if ! command -v curl >/dev/null 2>&1; then
        return 2
    fi

    curl -4 -sS -L --max-time 10 \
        -o /dev/null \
        -w '%{http_code}' \
        "http://example.com" |
        grep -Eq '^[23][0-9][0-9]$'
}

check_https() {
    if ! command -v curl >/dev/null 2>&1; then
        return 2
    fi

    curl -4 -sS -L --max-time 10 \
        -o /dev/null \
        -w '%{http_code}' \
        "https://example.com" |
        grep -Eq '^[23][0-9][0-9]$'
}

expect_pass() {
    description="$1"
    shift

    "$@"
    result=$?

    if [ "$result" -eq 0 ]; then
        pass "$description"
    elif [ "$result" -eq 2 ]; then
        skip "$description (required command unavailable)"
    else
        fail "$description"
    fi
}

expect_block() {
    description="$1"
    shift

    "$@"
    result=$?

    if [ "$result" -eq 0 ]; then
        fail "$description (unexpectedly reachable)"
    elif [ "$result" -eq 2 ]; then
        skip "$description (required command unavailable)"
    else
        pass "$description (connection unsuccessful)"
    fi
}

# -------------------- Start Testing --------------------------

echo
echo "============================================================"
echo " MANAGEMENT LAN SECURITY TESTS"
echo "============================================================"

echo "Expected client IP: 192.168.1.10"
echo "Expected gateway:   $GATEWAY"
echo

# -------------------- Network Verification -------------------

echo "1. MANAGEMENT NETWORK"

ACTUAL_IP=$(ip -4 -o addr show |
    awk '$4 ~ /^192\.168\.1\.10\// {print $4; exit}')

if [ -n "$ACTUAL_IP" ]; then
    pass "Ubuntu Admin has expected IP $ACTUAL_IP"
else
    fail "Ubuntu Admin does not have expected IP 192.168.1.10"
fi

ACTUAL_GATEWAY=$(ip route 2>/dev/null |
    awk '/^default/ {print $3; exit}')

if [ "$ACTUAL_GATEWAY" = "$GATEWAY" ]; then
    pass "Correct default gateway"
else
    fail "Incorrect default gateway (detected: ${ACTUAL_GATEWAY:-none})"
fi

# -------------------- Gateway and DNS ------------------------

echo
echo "2. GATEWAY AND DNS"

expect_pass "OPNsense gateway responds to ping" check_ping "$GATEWAY"

expect_pass "DNS resolution" check_dns

# -------------------- Firewall Administration ----------------

echo
echo "3. FIREWALL ADMINISTRATION"

expect_pass "OPNsense HTTPS GUI port 443 reachable" \
    check_tcp "$FIREWALL_IP" 443

# -------------------- Internet Connectivity -----------------

echo
echo "4. INTERNET CONNECTIVITY"

expect_pass "Public IP responds to ICMP" check_ping "$PUBLIC_IP"

expect_pass "HTTP access" check_http

expect_pass "HTTPS access" check_https

# -------------------- VLAN Isolation -------------------------

echo
echo "5. VLAN ISOLATION"

expect_block "Trusted VLAN ICMP access" check_ping "$TRUSTED_IP"

expect_block "IoT VLAN ICMP access" check_ping "$IOT_IP"

expect_block "Guest VLAN ICMP access" check_ping "$GUEST_IP"

# -------------------- Final Summary --------------------------

echo
echo "============================================================"
echo " MANAGEMENT TEST SUMMARY"
echo "============================================================"

echo "Passed:  $PASS_COUNT"
echo "Failed:  $FAIL_COUNT"
echo "Skipped: $SKIP_COUNT"

echo "============================================================"

if [ "$FAIL_COUNT" -eq 0 ]; then
    echo "RESULT: ALL EXECUTED TESTS PASSED"
    exit 0
else
    echo "RESULT: SOME TESTS FAILED"
    exit 1
fi
