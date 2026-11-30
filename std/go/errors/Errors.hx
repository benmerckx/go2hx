package std.go.errors;

final _errorType = {
	final method = new go._internal.internal.reflect.MethodType("error", {
		get: () -> go._internal.internal.reflect.GoType.signature(false, {get: () -> []},
			{get: () -> [go._internal.internal.reflect.GoType.basic(string_kind)]},
			{get: () -> go._internal.internal.reflect.GoType.invalidType})
	}, {get: () -> go._internal.internal.reflect.GoType.invalidType});
	var type = new go._internal.internal.reflect.Reflect._Type(go._internal.internal.reflect.GoType.interfaceType(false, [method]));
	new go._internal.internal.reflect.Reflect._Type_asInterface(go.Go.pointer(type), null);
};
