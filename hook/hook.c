/* Defilade plugin loader: the hook.
 *
 * Takes the place of the game's GodotSteam DLL. It loads the real one (kept beside it under another
 * name), passes everything through, and registers dfl/core.gd as the first Godot autoload.
 * Written against Godot's public GDExtension interface (core/extension/gdextension_interface.json).
 * If anything of ours fails, the game still gets its Steam DLL and runs as usual.
 */
#include <windows.h>
#include <stdint.h>
#include <stdio.h>

#define REAL_DLL L"libgodotsteam.beforedfl.dll"
#define LEVEL_SCENE 2
#define TYPE_STRING 4
#define TYPE_STRING_NAME 21
#define TYPE_OBJECT 24

typedef void (*Proc)(void);
typedef Proc (*GetProc)(const char *name);
typedef void (*LevelFn)(void *userdata, int level);
typedef struct { int minimum_level; void *userdata; LevelFn initialize; LevelFn deinitialize; } Init;
typedef uint8_t (*InitFn)(GetProc get_proc, void *library, Init *out);

typedef struct { int error; int32_t argument; int32_t expected; } CallError;
typedef union { uint64_t align; uint8_t bytes[64]; } Value;      /* larger than any Variant */
typedef void *(*GlobalGetSingleton)(const void *name);
typedef void (*StringNameNew)(void *out, const char *text, uint8_t is_static);
typedef void (*StringNew)(void *out, const char *text);
typedef void (*ToVariant)(void *out, void *value);
typedef ToVariant (*GetToVariant)(int type);
typedef void (*Destroy)(void *value);
typedef Destroy (*GetDestroy)(int type);
typedef void (*VariantCall)(void *self, const void *method, const void *const *args, int64_t count, void *ret, CallError *err);
typedef void (*PrintWarning)(const char *text, const char *function, const char *file, int32_t line, uint8_t notify);

static GetProc g_get;
static Init g_real;
static wchar_t g_dir[MAX_PATH];     /* the game folder, with a trailing backslash */

static void warn(const char *text) {
	PrintWarning print = (PrintWarning)g_get("print_warning");
	if (print) print(text, "dfl", "hook.c", 0, 0);
}

static int find_dir(void) {
	HMODULE self = NULL;
	if (!GetModuleHandleExW(GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS | GET_MODULE_HANDLE_EX_FLAG_UNCHANGED_REFCOUNT,
			(LPCWSTR)&find_dir, &self)) return 0;
	DWORD n = GetModuleFileNameW(self, g_dir, MAX_PATH);
	if (n == 0 || n >= MAX_PATH) return 0;
	wchar_t *slash = wcsrchr(g_dir, L'\\');
	if (!slash) return 0;
	slash[1] = 0;
	return 1;
}

static int exists(const wchar_t *name) {
	wchar_t path[MAX_PATH * 2];
	swprintf(path, MAX_PATH * 2, L"%ls%ls", g_dir, name);
	return GetFileAttributesW(path) != INVALID_FILE_ATTRIBUTES;
}

static void add_autoload(void) {
	if (!exists(L"dfl\\core.gd") || exists(L"dfl\\OFF")) return;

	GlobalGetSingleton singleton = (GlobalGetSingleton)g_get("global_get_singleton");
	StringNameNew name_new = (StringNameNew)g_get("string_name_new_with_latin1_chars");
	StringNew string_new = (StringNew)g_get("string_new_with_utf8_chars");
	GetToVariant to_variant = (GetToVariant)g_get("get_variant_from_type_constructor");
	GetDestroy destructor = (GetDestroy)g_get("variant_get_ptr_destructor");
	Destroy variant_destroy = (Destroy)g_get("variant_destroy");
	VariantCall call = (VariantCall)g_get("variant_call");
	if (!singleton || !name_new || !string_new || !to_variant || !destructor || !variant_destroy || !call) {
		warn("Defilade plugins: this engine version is missing a function. Plugins are off.");
		return;
	}

	char dir[MAX_PATH * 4], path[MAX_PATH * 4 + 32];
	if (!WideCharToMultiByte(CP_UTF8, 0, g_dir, -1, dir, sizeof dir, NULL, NULL)) return;
	for (char *c = dir; *c; c++) if (*c == '\\') *c = '/';
	snprintf(path, sizeof path, "*%sdfl/core.gd", dir);     /* "*": add it to the scene tree */

	Destroy free_name = destructor(TYPE_STRING_NAME), free_string = destructor(TYPE_STRING);
	ToVariant from_string = to_variant(TYPE_STRING), from_object = to_variant(TYPE_OBJECT);
	Value settings_name, method, key, value, v_settings, v_key, v_value, ret;
	CallError err = {0};

	name_new(&settings_name, "ProjectSettings", 0);
	void *settings = singleton(&settings_name);
	free_name(&settings_name);
	if (!settings) { warn("Defilade plugins: ProjectSettings not found. Plugins are off."); return; }

	name_new(&method, "set_setting", 0);
	string_new(&key, "autoload_prepend/DefiladePlugins");
	string_new(&value, path);
	from_object(&v_settings, &settings);
	from_string(&v_key, &key);
	from_string(&v_value, &value);
	const void *args[2] = {&v_key, &v_value};
	call(&v_settings, &method, args, 2, &ret, &err);
	if (err.error) warn("Defilade plugins: could not register the loader. Plugins are off.");
	else variant_destroy(&ret);
	variant_destroy(&v_value);
	variant_destroy(&v_key);
	variant_destroy(&v_settings);
	free_string(&value);
	free_string(&key);
	free_name(&method);
}

static void on_init(void *userdata, int level) {
	(void)userdata;
	if (level >= g_real.minimum_level && g_real.initialize) g_real.initialize(g_real.userdata, level);
	if (level == LEVEL_SCENE) add_autoload();
}

static void on_deinit(void *userdata, int level) {
	(void)userdata;
	if (level >= g_real.minimum_level && g_real.deinitialize) g_real.deinitialize(g_real.userdata, level);
}

__declspec(dllexport) uint8_t godotsteam_init(GetProc get_proc, void *library, Init *out) {
	wchar_t path[MAX_PATH * 2];
	g_get = get_proc;
	if (!find_dir()) { warn("Defilade plugins: could not find the game folder."); return 0; }
	swprintf(path, MAX_PATH * 2, L"%ls%ls", g_dir, REAL_DLL);
	HMODULE real = LoadLibraryExW(path, NULL, LOAD_WITH_ALTERED_SEARCH_PATH);
	InitFn init = real ? (InitFn)GetProcAddress(real, "godotsteam_init") : NULL;
	if (!init) {
		warn("Defilade plugins: the game's own Steam DLL is missing. Run Steam's 'Verify integrity of game files'.");
		return 0;
	}
	uint8_t ok = init(get_proc, library, out);
	if (!ok) return ok;
	g_real = *out;
	if (out->minimum_level > LEVEL_SCENE) out->minimum_level = LEVEL_SCENE;
	out->userdata = NULL;
	out->initialize = on_init;
	out->deinitialize = on_deinit;
	return ok;
}
