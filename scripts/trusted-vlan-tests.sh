
#!/bin/sh

# ============================================================
# Enterprise Network Segmentation and Firewall Security Lab
# Trusted VLAN Security Tests
#
# Client:  Alpine Trusted
# IP:      192.168.10.199
# Gateway: 192.168.10.1
# ============================================================

# -------------------- Configuration -------------------------

GATEWAY="192.168.10.1"
FIREWALL_IP="192.168.10.1"

IOT_IP="192.168.20.143"
GUEST_IP="192.168.30.174"

PUBLIC_IP="8.8.8.8"
DNS_TEST_DOMAIN="google.com"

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

check_web() {
    if ! command -v wget >/dev/null 2>&1; then
        return 2
    fi

    wget -q -T 10 -O /dev/null "$1"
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
echo " TRUSTED VLAN SECURITY TESTS"
echo "============================================================"

echo "Expected IP:      192.168.10.199"
echo "Expected gateway: $GATEWAY"
echo

# -------------------- Network Verification -------------------

echo "1. NETWORK CONFIGURATION"

ACTUAL_IP=$(ip -4 -o addr show |
    awk '$4 ~ /^192\.168\.10\.199\// {print $4; exit}')

if [ -n "$ACTUAL_IP" ]; then
    pass "Trusted client has expected IP $ACTUAL_IP"
else
    fail "Trusted client does not have expected IP"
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

expect_pass "Trusted gateway responds to ping" check_ping "$GATEWAY"

expect_pass "DNS resolution" check_dns

# -------------------- Internet Connectivity -----------------

echo
echo "3. INTERNET CONNECTIVITY"

expect_pass "Public IP responds to ICMP" check_ping "$PUBLIC_IP"

expect_pass "HTTP access" check_web "http://example.com"

expect_pass "HTTPS access" check_web "https://example.com"

# -------------------- Firewall Administration ----------------

echo
echo "4. FIREWALL RESTRICTIONS"

expect_block "Trusted access to OPNsense GUI" \
    check_tcp "$FIREWALL_IP" 443

# -------------------- Inter-VLAN Access ----------------------

echo
echo "5. AUTHORIZED INTER-VLAN ACCESS"

expect_pass "Trusted to IoT ICMP" check_ping "$IOT_IP"

expect_pass "Trusted to Guest ICMP" check_ping "$GUEST_IP"

expect_pass "Trusted to IoT SSH port 22" check_tcp "$IOT_IP" 22

# -------------------- Final Summary --------------------------

echo
echo "============================================================"
echo " TRUSTED VLAN TEST SUMMARY"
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
p