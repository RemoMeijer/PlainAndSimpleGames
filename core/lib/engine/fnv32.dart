/// A running FNV-1a 32-bit hash, for `Rules.hash`.
///
/// Our own arithmetic instead of `hashCode` or `Object.hash`: those may differ between runs,
/// devices and SDK versions, while saves store this value and check it on load. The result is
/// frozen forever. Immutable: every step returns a new value.
extension type const Fnv32._(int value) {
  /// The empty hash (the FNV offset basis).
  const Fnv32() : this._(0x811c9dc5);

  /// Hashes the low 8 bits of [b].
  Fnv32 byte(int b) =>
      Fnv32._(((value ^ (b & 0xFF)) * 0x01000193) & 0xFFFFFFFF);

  /// Hashes the low 32 bits of [v] as four bytes, least significant first.
  Fnv32 uint32(int v) => byte(v).byte(v >> 8).byte(v >> 16).byte(v >> 24);
}
