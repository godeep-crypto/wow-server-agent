# cert.sh — generate the authserver TLS cert and the client-side AuthServer.pem.
#
# WoW 3.3.5a clients pin a CA cert when talking to the realm authserver.
# If the cert isn't trusted on the client, you get the "This realm is not
# connected" / "server certificate invalid" loop. This file generates
# a self-signed CA + leaf cert, writes the server side to the authserver
# config, and writes the client-side AuthServer.pem for the WoW client.

CERT_DIR="${AC_HOME:-$HOME/wow-server}/certs"
DAYS_VALID="${CERT_DAYS_VALID:-3650}"

cert_generate_all() {
    local realm="${REALM_ADDRESS:-127.0.0.1}"
    info "generating self-signed CA + authserver cert for CN=$realm..."
    mkdir -p "$CERT_DIR"

    # 1) CA key + cert
    openssl genrsa -out "$CERT_DIR/ca.key" 2048 2>/dev/null
    openssl req -new -x509 -days "$DAYS_VALID" -key "$CERT_DIR/ca.key" \
        -out "$CERT_DIR/ca.crt" \
        -subj "/C=US/ST=NA/L=Private/O=wow-server-agent/CN=wow-server-agent CA" 2>/dev/null

    # 2) Server key + CSR
    openssl genrsa -out "$CERT_DIR/server.key" 2048 2>/dev/null
    openssl req -new \
        -key "$CERT_DIR/server.key" \
        -out "$CERT_DIR/server.csr" \
        -subj "/C=US/ST=NA/L=Private/O=wow-server-agent/CN=$realm" 2>/dev/null

    # 3) Sign with v3 SAN (CN alone is rejected by modern OpenSSL)
    cat > "$CERT_DIR/server.ext" <<EOF
authorityKeyIdentifier=keyid,issuer
basicConstraints=CA:FALSE
subjectAltName=@alt_names
[alt_names]
DNS.1=$realm
DNS.2=localhost
IP.1=$realm
IP.2=127.0.0.1
EOF

    openssl x509 -req -in "$CERT_DIR/server.csr" \
        -CA "$CERT_DIR/ca.crt" -CAkey "$CERT_DIR/ca.key" \
        -CAcreateserial -out "$CERT_DIR/server.crt" \
        -days "$DAYS_VALID" -sha256 \
        -extfile "$CERT_DIR/server.ext" 2>&1 | tee -a "$LOG_FILE"

    # 4) Concatenate PEM for the authserver (key + leaf)
    cat "$CERT_DIR/server.key" "$CERT_DIR/server.crt" > "$CERT_DIR/authserver.pem"
    chmod 600 "$CERT_DIR/authserver.pem"

    ok "wrote:"
    ok "  CA:         $CERT_DIR/ca.crt"
    ok "  server key: $CERT_DIR/server.key"
    ok "  server crt: $CERT_DIR/server.crt"
    ok "  authserver: $CERT_DIR/authserver.pem (used by authserver.conf TLS)"
}

# Build the client-side AuthServer.pem. This is what goes into the WoW
# client's `Data/` folder (or, on 3.3.5a, the realm-specific load path).
# The chain order is: leaf, intermediate(s), root.
cert_client_pem() {
    out="${1:-$CERT_DIR/AuthServer.pem}"
    {
        cat "$CERT_DIR/server.crt"
        cat "$CERT_DIR/ca.crt"
    } > "$out"
    ok "client AuthServer.pem written: $out"
    ok "copy this into the WoW client directory at the realm's data path."
}
