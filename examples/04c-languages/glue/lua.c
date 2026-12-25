/* lua.c: the interpreter of Lua inside the process. The whole bridge is this file; a real
 * application adds functions that let the script call the Android API. */
#include <jni.h>
#include "lauxlib.h"
#include "lua.h"
#include "lualib.h"

static lua_State *lua; /* created at the first call, then kept */

/* [snippet:embed] */
/* Run longest(limit) of the script, given as text at each call and compiled at the first one. */
JNIEXPORT jlong JNICALL
Java_org_example_polyglot_Natives_lua(JNIEnv *env, jclass cls, jint limit, jstring script)
{
    (void)cls;
    if (!lua) {
        const char *text = (*env)->GetStringUTFChars(env, script, NULL);
        lua = luaL_newstate();
        luaL_openlibs(lua);
        if (luaL_dostring(lua, text)) /* compile to the bytecode of Lua, then run */
            return -1;
        (*env)->ReleaseStringUTFChars(env, script, text);
    }
    lua_getglobal(lua, "longest");
    lua_pushinteger(lua, limit);
    if (lua_pcall(lua, 1, 1, 0) != LUA_OK) /* 1 argument, 1 result */
        return -1;
    jlong result = lua_tointeger(lua, -1);
    lua_pop(lua, 1);
    return result;
}
/* [/snippet] */
