package sdl3;

/** A native address. `null` is the C `NULL`. **/
#if hl
typedef Ptr = hl.Bytes;
#else
typedef Ptr = cpp.Pointer<Opaque>;

/** Its own type so that hxsdl3.h can teach hxcpp to compare these pointers inside arrays. **/
@:include("hxsdl3.h") @:native("hxsdl_opaque") @:structAccess
extern class Opaque {}
#end
