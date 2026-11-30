package go.maps;

// The runtime's map copy (maps.Clone): the map in the interface value,
// copied through IMap (GoMap<Dynamic, Dynamic> would pick one map class
// statically, whatever the map is).
function _clone(_m) {
	final map:haxe.Constraints.IMap<Dynamic, Dynamic> = _m.value;
	return new go.AnyInterface(map.copy(), _m.type);
}
