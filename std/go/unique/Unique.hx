package go.unique;

// (the runtime's type descriptors behind abi.TypeFor are not here: Unique)
function make(_value) {
	return new go._internal.unique.Unique_handle.Handle(go._internal.internal.Unique.canonical(_value));
}
