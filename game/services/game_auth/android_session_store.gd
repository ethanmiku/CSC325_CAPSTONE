extends "res://services/game_auth/session_store.gd"
## Encrypts the session with an app-scoped Android Keystore key.

const KEY_ALIAS := "blackwood.game-session.v1"
const GCM_IV_BYTES := 12
const GCM_TAG_BITS := 128

var _java: Object


static func create_store() -> RefCounted:
	var runtime := Engine.get_singleton("AndroidRuntime")
	if runtime == null or not Engine.has_singleton("JavaClassWrapper"):
		return null
	var activity: Object = runtime.getActivity()
	if activity == null:
		return null
	var directory: Object = activity.getNoBackupFilesDir()
	if directory == null:
		return null
	var script := load("res://services/game_auth/android_session_store.gd")
	return script.new(str(directory.getAbsolutePath()).path_join("game-session.dat"))


func _init(storage_path: String) -> void:
	super(storage_path)
	_java = Engine.get_singleton("JavaClassWrapper")


func _transform(operation: String, encoded: String) -> String:
	var encrypt := operation == "protect"
	var payload := Marshalls.base64_to_raw(encoded)
	if payload.is_empty() or (not encrypt and payload.size() <= GCM_IV_BYTES):
		return ""
	var key := _session_key(encrypt)
	if key == null:
		return ""
	var cipher_class: Object = _java.wrap("javax.crypto.Cipher")
	var cipher: Object = cipher_class.getInstance("AES/GCM/NoPadding")
	if cipher == null:
		return ""
	if encrypt:
		cipher.init(cipher_class.ENCRYPT_MODE, key)
		if _java.get_exception() != null:
			return ""
		var iv: Variant = cipher.getIV()
		var ciphertext: Variant = cipher.doFinal(payload)
		if not iv is PackedByteArray or iv.size() != GCM_IV_BYTES or not ciphertext is PackedByteArray:
			return ""
		return Marshalls.raw_to_base64(iv + ciphertext)

	var spec_class: Object = _java.wrap("javax.crypto.spec.GCMParameterSpec")
	var spec: Object = spec_class.GCMParameterSpec(GCM_TAG_BITS, payload.slice(0, GCM_IV_BYTES))
	if spec == null:
		return ""
	cipher.init(cipher_class.DECRYPT_MODE, key, spec)
	if _java.get_exception() != null:
		return ""
	var plaintext: Variant = cipher.doFinal(payload.slice(GCM_IV_BYTES))
	return Marshalls.raw_to_base64(plaintext) if plaintext is PackedByteArray else ""


func _session_key(create_if_missing: bool) -> Object:
	var keystore_class: Object = _java.wrap("java.security.KeyStore")
	var keystore: Object = keystore_class.getInstance("AndroidKeyStore")
	if keystore == null:
		return null
	keystore.load(null)
	if _java.get_exception() != null:
		return null
	# getKey takes a char array, which Godot's Java bridge cannot pass as null.
	var entry: Object = keystore.getEntry(KEY_ALIAS, null)
	if entry != null:
		return entry.getSecretKey()
	if not create_if_missing or _java.get_exception() != null:
		return null
	var builder_class: Object = _java.wrap("android.security.keystore.KeyGenParameterSpec$Builder")
	var properties: Object = _java.wrap("android.security.keystore.KeyProperties")
	var builder: Object = builder_class.call(
		"KeyGenParameterSpec$Builder", KEY_ALIAS, properties.PURPOSE_ENCRYPT | properties.PURPOSE_DECRYPT
	)
	if builder == null:
		return null
	if builder.setBlockModes(PackedStringArray(["GCM"])) == null:
		return null
	if builder.setEncryptionPaddings(PackedStringArray(["NoPadding"])) == null:
		return null
	var spec: Object = builder.build()
	if spec == null:
		return null
	var generator_class: Object = _java.wrap("javax.crypto.KeyGenerator")
	var generator: Object = generator_class.getInstance("AES", "AndroidKeyStore")
	if generator == null:
		return null
	generator.init(spec)
	if _java.get_exception() != null:
		return null
	return generator.generateKey()
