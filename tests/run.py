import ctypes as c, ctypes.util, os
from pathlib import Path
os.chdir(Path(__file__).resolve().parents[1]); lua=c.CDLL(ctypes.util.find_library('lua5.4') or 'liblua5.4.so.0'); lua.luaL_newstate.restype=c.c_void_p
L=lua.luaL_newstate(); lua.luaL_openlibs.argtypes=[c.c_void_p];lua.luaL_openlibs(L)
lua.luaL_loadfilex.argtypes=[c.c_void_p,c.c_char_p,c.c_char_p];lua.lua_pcallk.argtypes=[c.c_void_p,c.c_int,c.c_int,c.c_int,c.c_longlong,c.c_void_p];lua.lua_tolstring.argtypes=[c.c_void_p,c.c_int,c.c_void_p];lua.lua_tolstring.restype=c.c_char_p;lua.lua_close.argtypes=[c.c_void_p]
try:
 r=lua.luaL_loadfilex(L,b'tests/fake-game.lua',None) or lua.lua_pcallk(L,0,0,0,0,None)
 if r: raise RuntimeError(lua.lua_tolstring(L,-1,None).decode())
finally:lua.lua_close(L)
