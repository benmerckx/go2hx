
package go._internal.internal.reflect;
@:structInit
class MethodType {
	// the receiver of every reflected method (generated code does not record
	// one), made on first use: the types' initializers may run before statics
	public static var noRecv(get, never):GoType.GoTypeRef<GoType>;
	static var recvRef:Null<GoType.GoTypeRef<GoType>> = null;

	static function get_noRecv()
		return recvRef ??= {get: () -> GoType.invalidType};

	public var name:String;
	public var type:GoType.GoTypeRef<GoType>;
	public var recv:GoType.GoTypeRef<GoType>;

	public function new(name, type, recv) {
		this.name = name;
		this.type = type;
		this.recv = recv;
	}

	function string():String
		return name;

	public function toString()
		return '$name: $type';
}