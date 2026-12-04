# std.codec (nested modules)

Implemented:
- `std.codec.json` / `std.codec.toml` / `std.codec.csv` — convenience layers over the existing real JSON, TOML and CSV parsers.
- `std.codec.yaml` — block mappings/sequences, nesting, comments, quoted/plain scalars; flattened path access.
- `std.codec.xml` — elements, attributes, text, comments, PI and CDATA; entity decode and escaped serialization.
- `std.codec.msgpack` — nil/bool/int/float64/str/bin/array/map encode and decode.
- `std.codec.cbor` — uint/negative int/bytes/text/array/map/bool/null/float64 encode and decode.
- `std.codec.protobuf` — varint, bool, length-delimited and fixed32/fixed64 wire fields.

Not implemented:
- YAML anchors/aliases, flow collections, block scalars, multi-document streams.
- XML DTD validation, namespace resolution, external entities and XPath.
- MessagePack extension types and float32 decode; CBOR tags, indefinite lengths and half/single floats; Protobuf schemas, packed repeated fields and groups.
- Any unsupported construct returns false/error from the parser or records an error; it is not silently accepted.
