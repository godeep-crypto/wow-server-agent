# Client doesn't trust the authserver's self-signed cert
platforms: all
severity: high
grep_pattern: server certificate invalid|SSL_CTX_load_verify_locations|unable to get local issuer certificate|unable to verify the first certificate
fix: bash -c 'cp ${AC_HOME:-$HOME/wow-server}/certs/AuthServer.pem "${WOW_CLIENT_DIR:-./wow_client}/Data/" && echo "copied AuthServer.pem into client Data/ — log in again"'
notes: WoW 3.3.5a pins a CA cert chain for authserver connections. A self-signed server cert will be rejected unless the same CA cert (or the cert chain) is present in the client's Data/ directory. The cert.sh step generates AuthServer.pem (server cert + CA concatenated) and the install.sh step copies it into WOW_CLIENT_DIR/Data/. If the user reports the cert error post-install, this is the fix.
