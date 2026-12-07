class_name Share
## Compartir el juego por WhatsApp: envía el propio APK instalado.
##
## Sin plugins: usa el puente Java de Godot (AndroidRuntime + JavaClassWrapper).
##  1. Copia el APK instalado (getPackageCodePath) a la carpeta de datos de la app.
##  2. Pide una URI content:// al FileProvider que Godot ya declara en el manifiesto
##     (autoridad "<paquete>.fileprovider", con la carpeta de datos como "filesRoot").
##  3. Abre WhatsApp (o WhatsApp Business) con ACTION_SEND. Si no está instalado, el
##     selector de Android.

const APK_NAME := "aprendiz-del-relojero.apk"
const MIME_APK := "application/vnd.android.package-archive"
const WHATSAPP := ["com.whatsapp", "com.whatsapp.w4b"]
const MESSAGE := "¡Juega La Aprendiz del Relojero! Instala este APK en Android (permite instalar apps de esta fuente si te lo pide)."
## Intent.parseUri: permite conservar FLAG_GRANT_READ_URI_PERMISSION en launchFlags.
const URI_ALLOW_UNSAFE := 4
const FLAG_GRANT_READ_URI_PERMISSION := 1


static func available() -> bool:
	return OS.get_name() == "Android" and Engine.has_singleton("AndroidRuntime")


## Devuelve "" si se abrió WhatsApp (o el selector) o un mensaje de error para mostrar.
static func share_apk() -> String:
	if not available():
		return "Compartir el APK solo funciona en el teléfono (Android)."
	var rt: Object = Engine.get_singleton("AndroidRuntime")
	var activity = rt.getActivity()
	var ctx = rt.getApplicationContext()
	if activity == null or ctx == null:
		return "No se pudo acceder a Android."

	# 1. Copia del APK instalado a files/ (la carpeta que publica el FileProvider)
	# FileAccess de Godot no puede abrir /data/app/…: se lee con java.nio desde Java.
	var src: String = ctx.getPackageCodePath()
	var src_path = JavaClassWrapper.wrap("java.nio.file.Paths").call("get", src, PackedStringArray())
	var bytes = null
	if not _java_failed() and src_path != null:
		bytes = JavaClassWrapper.wrap("java.nio.file.Files").readAllBytes(src_path)
	if _java_failed() or not bytes is PackedByteArray or (bytes as PackedByteArray).is_empty():
		return "No se pudo leer el APK instalado."
	var f := FileAccess.open("user://" + APK_NAME, FileAccess.WRITE)
	if f == null:
		return "No se pudo copiar el APK (%s)." % error_string(FileAccess.get_open_error())
	f.store_buffer(bytes)
	f.close()

	# 2. URI content:// del FileProvider
	var file = ctx.getFileStreamPath(APK_NAME)
	var provider := JavaClassWrapper.wrap("androidx.core.content.FileProvider")
	var uri = provider.getUriForFile(ctx, str(ctx.getPackageName()) + ".fileprovider", file)
	if _java_failed() or uri == null:
		return "No se pudo preparar el APK para compartir."

	# 3. Intent ACTION_SEND con el APK (y un texto) hacia WhatsApp
	var intent_class := JavaClassWrapper.wrap("android.content.Intent")
	var intent = intent_class.parseUri("intent:#Intent;action=android.intent.action.SEND;type=%s;launchFlags=0x%x;end"
		% [MIME_APK, FLAG_GRANT_READ_URI_PERMISSION], URI_ALLOW_UNSAFE)
	if _java_failed() or intent == null:
		return "No se pudo crear el mensaje."
	intent.putExtra("android.intent.extra.STREAM", uri)
	intent.putExtra("android.intent.extra.TEXT", MESSAGE)
	intent.addFlags(FLAG_GRANT_READ_URI_PERMISSION)
	# Sin <queries> en el manifiesto Android 11+ no deja ver si WhatsApp está instalado:
	# se intenta abrirlo directamente y, si no existe (ActivityNotFoundException), se pasa
	# al siguiente y por último al selector de Android.
	for pkg in WHATSAPP:
		intent.setPackage(pkg)
		activity.startActivity(intent)
		if not _java_failed():
			return ""
	intent.setPackage(null)
	activity.startActivity(intent_class.createChooser(intent, "Compartir el juego"))
	if _java_failed():
		return "No se pudo abrir WhatsApp ni el selector para compartir."
	return ""


## true (y la registra) si la última llamada a Java lanzó una excepción.
static func _java_failed() -> bool:
	var e = JavaClassWrapper.get_exception()
	if e != null:
		push_warning("Share: excepción de Java: %s" % str(e.toString()))
		return true
	return false
