# std.net (nested modules)

Implemented:
- `std.net.event` — readiness loop: epoll on Linux, kqueue on macOS/BSD, unsupported on Windows.
- `std.net.dns` — `getaddrinfo` resolution (IPv4/IPv6), reverse lookup, numeric-address test.
- `std.net.unix` — AF_UNIX listen/connect/accept/send/recv.
- `std.net.uri` — RFC 3986-style parse, percent encode/decode, query helpers, simple relative join.
- `std.net.mime` — extension/MIME table, text test, byte-signature sniffing.
- `std.net.http` — HTTP/1.1 request builder, response/request parser, client GET/POST, server accept/read/write helpers.
- `std.net.websocket` — RFC 6455 handshake (SHA-1 + Base64), frame encode/decode with masking, text/binary/ping/pong/close.
- `std.net.tls` — real OpenSSL client via runtime `dlopen` when libssl is present; `tlsAvailable()` reports capability.

Existing flat TCP/UDP facilities remain in `std.net` (`tcpListen`, `tcpConnect`, `udpBind`, ...).

Not implemented:
- TLS throws `E_NOT_IMPLEMENTED` when no loadable libssl; it never downgrades to plaintext. Certificate hostname verification additionally requires `SSL_set1_host` and is refused otherwise.
- HTTP/2, chunked transfer decoding, keep-alive pooling and server routing are not implemented; the client reads to EOF with `Connection: close`.
- WebSocket `permessage-deflate` and extensions are absent.
- IOCP is not implemented; Windows uses `std.io.poll`/`std.net` sockets where available.
- No URI normalization beyond parsing/percent coding.
