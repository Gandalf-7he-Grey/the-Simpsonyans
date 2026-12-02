class_name FlagBox
extends RefCounted
## Opens the sealed flag: SHA-256 counter-mode keystream + HMAC-SHA256 tag (encrypt-then-MAC).
## Blob layout: nonce (8) | encrypted flag | tag (6). Sealed by tools/seal_flags.py.
## This is obfuscation (the flag never sits in the build as plain text), not real secrecy.

const NONCE_LEN := 8
const TAG_LEN := 6


static func unseal(blob: PackedByteArray, secret: PackedByteArray) -> String:
	if blob.size() <= NONCE_LEN + TAG_LEN:
		return ""
	var nonce := blob.slice(0, NONCE_LEN)
	var body := blob.slice(NONCE_LEN, blob.size() - TAG_LEN)
	var tag := blob.slice(blob.size() - TAG_LEN)
	var expected := Crypto.new().hmac_digest(HashingContext.HASH_SHA256, secret, nonce + body)
	if expected.slice(0, TAG_LEN) != tag:
		return ""
	var stream := _keystream(secret, nonce, body.size())
	var plain := PackedByteArray()
	plain.resize(body.size())
	for i in body.size():
		plain[i] = body[i] ^ stream[i]
	return plain.get_string_from_utf8()


static func _keystream(secret: PackedByteArray, nonce: PackedByteArray, length: int) -> PackedByteArray:
	var stream := PackedByteArray()
	var counter := 0
	while stream.size() < length:
		var ctx := HashingContext.new()
		ctx.start(HashingContext.HASH_SHA256)
		ctx.update(secret + nonce + PackedByteArray([
			(counter >> 24) & 255, (counter >> 16) & 255, (counter >> 8) & 255, counter & 255]))
		stream.append_array(ctx.finish())
		counter += 1
	return stream.slice(0, length)
