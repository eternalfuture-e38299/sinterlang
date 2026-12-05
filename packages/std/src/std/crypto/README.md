# std.crypto (nested modules)

Implemented:
- `std.crypto.sha` — SHA-1, SHA-256 and HMAC-SHA256 as hex or raw bytes; constant-time comparison.
- `std.crypto.chacha20` — ChaCha20 keystream/block, Poly1305, and ChaCha20-Poly1305 AEAD (RFC 8439 vectors pass).
- `std.crypto.rng` — OS CSPRNG via `getrandom` with `/dev/urandom` fallback, uniform bounded integers, random hex.
- `std.crypto.pki` — RSA and ECDSA key generation/sign/verify plus X.509 parse/verify, backed by **statically linked mbedTLS** (`pkiBackend() == "mbedtls"`).

## PKI backend and formats

`std.crypto.pki` uses mbedTLS 3.x through `embed C`; it never loads a library at
runtime (`std.dl` is the only std module allowed to do that).

| Function | Format |
|---|---|
| `rsaGenerate(bits)` | PEM private key; `bits` 1024..8192, multiple of 8 |
| `rsaSign(privateKey, data)` | RSA PKCS#1 v1.5 + SHA-256, raw signature bytes |
| `rsaVerify(publicKey, data, sig)` | PEM public or private key |
| `ecGenerate(curve)` | PEM private key; `p-256`/`secp256r1`, `p-384`, `p-521`, `secp256k1` |
| `ecSign(privateKey, data)` | ECDSA/SHA-256, DER signature bytes |
| `ecVerify(publicKey, data, sig)` | PEM public or private key |
| `certificateParse(pem)` | `subject:`, `issuer:`, `serial:`, `not_before:`, `not_after:` lines |
| `certificateVerify(cert, host)` | chain + hostname + current validity time |

Key generation and signing throw `error[E_PKI]` on invalid input. Signature
verification returns `false` for a bad signature, wrong key type, or malformed
certificate. Certificate verification first tries the platform trust store and
then the caller-supplied chain (signatures, validity and hostname are checked in
both paths), so self-signed/offline chains work without network access.

Trust-store paths:

| Target | Paths |
|---|---|
| Android | `/apex/com.android.conscrypt/cacerts`, `/system/etc/security/cacerts` |
| Linux/macOS | `/etc/ssl/certs/ca-certificates.crt`, `/etc/pki/tls/certs/ca-bundle.crt`, `/etc/ssl/cert.pem` |
| Override (all targets) | `SINTER_ANDROID_CA` — PEM file or directory, checked before the platform paths |

`certificateVerifyStrict(cert, host)` never treats the presented chain as its
own anchor. It throws `error[E_PKI]` when no trust store can be loaded and
`trustStoreReport()` lists the paths that were inspected, so Android apps get a
clear diagnostic instead of a silent failure. `certificateVerify` keeps the
permissive caller-chain fallback for offline/self-signed chains.

The build frontend adds the static archives only when a project imports
`std.crypto.pki`:

```
target_include_directories(<target> PRIVATE "/usr/include/mbedtls3")
target_link_directories(<target> PRIVATE "/usr/lib/mbedtls3")
target_link_libraries(<target> PRIVATE -Wl,-Bstatic mbedtls mbedx509 mbedcrypto -Wl,-Bdynamic)
```

Projects that do not import the module are not linked against mbedTLS. Set the
include/library prefixes by installing the distribution's static mbedTLS 3.x
development package; the frontend probes `/usr/include/mbedtls3`, `/usr/include`,
`/usr/lib/mbedtls3`, `/usr/lib/x86_64-linux-gnu`, `/usr/lib`, `/usr/lib64` and
`/usr/local/lib`.

Still not implemented: AES-GCM, Ed25519/X25519, password hashing
(Argon2/bcrypt/scrypt). Existing `std.aes`/`std.md5` remain separate modules.
