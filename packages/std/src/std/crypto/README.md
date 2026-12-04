# std.crypto (nested modules)

Implemented:
- `std.crypto.sha` — SHA-1, SHA-256 and HMAC-SHA256 as hex or raw bytes; constant-time comparison.
- `std.crypto.chacha20` — ChaCha20 keystream/block, Poly1305, and ChaCha20-Poly1305 AEAD (RFC 8439 vectors pass).
- `std.crypto.rng` — OS CSPRNG via `getrandom` with `/dev/urandom` fallback, uniform bounded integers, random hex.

Not implemented:
- `std.crypto.pki` exposes RSA/EC key generation, signing, verification and X.509 parsing as explicit `E_NOT_IMPLEMENTED`; no PKI library is linked.
- AES-GCM, Ed25519/X25519, password hashing (Argon2/bcrypt/scrypt) and certificate chain validation are absent.
- Existing `std.aes`/`std.md5` remain separate modules.
